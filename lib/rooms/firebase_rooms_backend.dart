import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../services/google_sign_in_gate.dart';
import 'rooms_backend.dart';
import 'rooms_models.dart';

/// Game Rooms on Firebase: Google sign-in through Firebase Auth, rooms and
/// shared scores in Firestore, membership changes through Cloud Functions
/// (see firebase/functions), and pushes through FCM.
///
/// Clients only write two things directly, both checked by
/// firebase/firestore.rules: their own private user document (name and push
/// tokens) and their own shared scores. Rooms and members change only
/// through the callable functions.
class FirebaseRoomsBackend implements RoomsBackend {
  FirebaseRoomsBackend({
    FirebaseAuth? auth,
    FirebaseFirestore? db,
    FirebaseFunctions? functions,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _db = db ?? FirebaseFirestore.instance,
        _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;
  String? _name;

  @override
  bool get isDemo => false;

  @override
  String? get uid => _auth.currentUser?.uid;

  @override
  String? get playerName => _name;

  DocumentReference<Map<String, dynamic>> get _me =>
      _db.collection('users').doc(uid);

  @override
  Future<void> restore() async {
    // Right after a fresh start Firebase may still be reading the saved
    // sign-in, so wait for its first answer before deciding.
    try {
      await _auth.authStateChanges().first.timeout(const Duration(seconds: 5));
    } catch (_) {}
    if (uid == null) return;
    try {
      final snap = await _me.get();
      _name = snap.data()?['name'] as String?;
    } catch (_) {}
  }

  @override
  Future<void> signIn() async {
    try {
      final g = await GoogleSignInGate.ready();
      final account = await g.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw RoomsException('Google sign-in did not return an ID token.');
      }
      await _auth.signInWithCredential(
        GoogleAuthProvider.credential(idToken: idToken),
      );
      await restore();
    } on GoogleSignInException catch (e) {
      final why = e.description ?? '';
      if (_needsBrowserFallback(e)) {
        // Some phones' Google account service refuses the in-app sign-in
        // ("[16] Account reauth failed") even when the app is set up
        // correctly. Signing in through Google's web page in a browser tab
        // doesn't go through that service, so try that instead.
        await _signInWithBrowser(why);
        return;
      }
      if (e.code == GoogleSignInExceptionCode.canceled) {
        // Android also reports setup problems (an unregistered signing
        // certificate, for one) as "canceled", so show Google's own reason.
        throw RoomsException(why.isEmpty
            ? 'Google sign-in was cancelled (Google gave no reason).'
            : 'Google sign-in was cancelled ($why).');
      }
      throw RoomsException('Google sign-in failed: ${why.isEmpty ? e.code.name : why}');
    } on FirebaseAuthException catch (e) {
      throw RoomsException(e.message ?? 'Sign-in failed (${e.code}).');
    }
  }

  /// A real user cancel comes back with no reason; Google's account service
  /// failing comes back as "canceled" or an unknown error with a reason.
  static bool _needsBrowserFallback(GoogleSignInException e) {
    final why = e.description ?? '';
    if (why.isEmpty) return false;
    return e.code == GoogleSignInExceptionCode.canceled ||
        e.code == GoogleSignInExceptionCode.unknownError;
  }

  Future<void> _signInWithBrowser(String firstError) async {
    try {
      await _auth.signInWithProvider(
        GoogleAuthProvider()..setCustomParameters({'prompt': 'select_account'}),
      );
      await restore();
    } on FirebaseAuthException catch (e) {
      if (e.code == 'web-context-canceled' || e.code == 'canceled') {
        throw RoomsException('Google sign-in was cancelled.');
      }
      throw RoomsException(
          'Google sign-in failed ($firstError; browser: ${e.message ?? e.code}).');
    }
  }

  @override
  Future<void> signOut() async {
    _name = null;
    await _auth.signOut();
  }

  Future<Map<String, dynamic>> _call(String name, [Map<String, dynamic>? data]) async {
    try {
      final res = await _functions.httpsCallable(name).call<Object?>(data ?? {});
      final out = res.data;
      return out is Map ? out.cast<String, dynamic>() : const {};
    } on FirebaseFunctionsException catch (e) {
      throw RoomsException(e.message ?? 'Something went wrong (${e.code}).');
    }
  }

  @override
  Future<void> setPlayerName(String name) async {
    await _call('setPlayerName', {'name': name});
    _name = name;
  }

  @override
  Stream<List<RoomSummary>> rooms() {
    final me = uid;
    if (me == null) return Stream.value(const []);
    return _db
        .collection('rooms')
        .where('memberIds', arrayContains: me)
        .snapshots()
        .map((q) => [
              for (final d in q.docs)
                RoomSummary(
                  id: d.id,
                  name: d['name'] as String,
                  color: (d['color'] as num).toInt(),
                  ownerId: d['ownerId'] as String,
                  memberCount: (d['memberIds'] as List).length,
                  code: d.data()['code'] as String?,
                  style: RoomStyle(
                    font: d.data()['plateFont'] as String? ?? 'righteous',
                    effect: d.data()['plateEffect'] as String? ?? 'plain',
                  ).safe,
                ),
            ]..sort((a, b) => a.name.compareTo(b.name)));
  }

  @override
  Stream<List<RoomMember>> members(String roomId) => _db
      .collection('rooms/$roomId/members')
      .snapshots()
      .map((q) => [
            for (final d in q.docs)
              RoomMember(
                uid: d.id,
                name: d['name'] as String,
                role: d['role'] as String,
              ),
          ]);

  @override
  Stream<List<SharedScore>> scores(String roomId) {
    final me = uid;
    if (me == null) return Stream.value(const []);
    return _db
        .collection('rooms/$roomId/scores')
        .where('audience', arrayContainsAny: [me, '*'])
        .snapshots()
        .map((q) => [for (final d in q.docs) _score(d)]);
  }

  static SharedScore _score(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data();
    return SharedScore(
      id: d.id,
      uid: m['uid'] as String,
      gameKey: m['gameKey'] as String,
      gameTitle: m['gameTitle'] as String,
      systemName: m['systemName'] as String,
      systemKey: m['systemKey'] as String?,
      score: (m['score'] as num).toInt(),
      achievedOn: m['achievedOn'] as String,
      mode: m['mode'] as String?,
      difficulty: m['difficulty'] as String?,
      artFile: m['artFile'] as String?,
    );
  }

  @override
  Future<RoomSummary> createRoom({
    required String name,
    required int color,
    RoomStyle style = RoomStyle.standard,
  }) async {
    final r = await _call('createRoom', {
      'name': name,
      'color': color,
      'plateFont': style.font,
      'plateEffect': style.effect,
    });
    return RoomSummary(
      id: r['roomId'] as String,
      name: name,
      color: color,
      ownerId: uid!,
      memberCount: 1,
      code: r['code'] as String?,
      style: style,
    );
  }

  @override
  Future<String> joinRoom(String code) async =>
      (await _call('joinRoom', {'code': cleanRoomCode(code)}))['roomId'] as String;

  @override
  Future<String> resetCode(String roomId) async =>
      (await _call('resetRoomCode', {'roomId': roomId}))['code'] as String;

  @override
  Future<void> updateRoom(
    String roomId, {
    required String name,
    required int color,
    RoomStyle style = RoomStyle.standard,
  }) =>
      _call('updateRoom', {
        'roomId': roomId,
        'name': name,
        'color': color,
        'plateFont': style.font,
        'plateEffect': style.effect,
      });

  @override
  Future<void> transferAndLeave(String roomId, String newOwnerUid) =>
      _call('transferAndLeave', {'roomId': roomId, 'newOwner': newOwnerUid});

  @override
  Future<void> deleteRoom(String roomId) =>
      _call('deleteRoom', {'roomId': roomId});

  @override
  Future<void> leaveRoom(String roomId) => _call('leaveRoom', {'roomId': roomId});

  @override
  Future<void> removeMember(String roomId, String memberUid) =>
      _call('removeMember', {'roomId': roomId, 'uid': memberUid});

  @override
  Future<void> shareScore(
    String roomId,
    ShareRequest r, {
    List<String>? audience,
  }) async {
    final me = uid;
    if (me == null) throw RoomsException('Sign in first.');
    // Exactly these fields; the rules reject anything else.
    await _db.collection('rooms/$roomId/scores').add({
      'uid': me,
      'gameKey': r.gameKey,
      'gameTitle': r.gameTitle,
      'systemName': r.systemName,
      'systemKey': r.systemKey,
      'score': r.score,
      'achievedOn': r.achievedOn,
      'mode': r.mode,
      'difficulty': r.difficulty,
      'artFile': r.artFile,
      'audience': audience == null ? ['*', me] : {...audience, me}.toList(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> unshareScore(String roomId, String scoreId) =>
      _db.doc('rooms/$roomId/scores/$scoreId').delete();

  @override
  Future<void> registerForPush() async {
    final me = uid;
    if (me == null) return;
    final m = FirebaseMessaging.instance;
    final perm = await m.requestPermission();
    if (perm.authorizationStatus == AuthorizationStatus.denied) return;
    final registered = m.onRegistered.first;
    await m.register();
    final token = await registered.timeout(const Duration(seconds: 20));
    await _me.set({
      'pushTokens': FieldValue.arrayUnion([token]),
    }, SetOptions(merge: true));
  }

  @override
  Future<void> deleteAccount() async {
    await _call('deleteAccount');
    _name = null;
    await _auth.signOut();
  }
}
