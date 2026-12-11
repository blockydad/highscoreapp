import 'dart:async';
import 'dart:math';

import 'rooms_backend.dart';
import 'rooms_models.dart';

/// Sample rooms kept in memory, for trying the screens before Firebase is
/// configured and for widget tests. Nothing leaves the phone.
class DemoRoomsBackend implements RoomsBackend {
  DemoRoomsBackend({bool seeded = true, Random? random})
      : _random = random ?? Random() {
    if (seeded) _seed();
  }

  final Random _random;
  String? _uid;
  String? _name;
  final Map<String, _DemoRoom> _rooms = {};
  final _changes = StreamController<void>.broadcast();
  int _nextId = 1;

  static const String me = 'demo-you';

  @override
  bool get isDemo => true;

  @override
  String? get uid => _uid;

  @override
  String? get playerName => _name;

  void _notify() => _changes.add(null);

  Stream<T> _watch<T>(T Function() read) async* {
    yield read();
    await for (final _ in _changes.stream) {
      yield read();
    }
  }

  void _seed() {
    final club = _DemoRoom(
      id: 'demo-club',
      name: 'Saturday Arcade Club',
      color: roomColors[0],
      ownerId: 'demo-dana',
      code: 'K7Q2XD',
    );
    club.members.addAll({
      'demo-dana': const RoomMember(uid: 'demo-dana', name: 'DANA', role: 'owner'),
      'demo-mike': const RoomMember(uid: 'demo-mike', name: 'MIKE', role: 'member'),
      'demo-kate': const RoomMember(uid: 'demo-kate', name: 'KATE', role: 'member'),
    });
    void add(String uid, String title, int score, String on) {
      club.scores.add(
        _DemoScore(
          SharedScore(
            id: 'seed-${club.scores.length}',
            uid: uid,
            gameKey: gameKeyFor('atari-2600', 'Atari 2600', title),
            gameTitle: title,
            systemName: 'Atari 2600',
            systemKey: 'atari-2600',
            score: score,
            achievedOn: on,
            mode: 'Game 1',
            difficulty: 'A',
          ),
          null,
        ),
      );
    }

    add('demo-dana', 'Joust', 24100, '2026-12-06');
    add('demo-mike', 'Joust', 17300, '2026-12-01');
    add('demo-kate', 'Missile Command', 19020, '2026-11-28');
    add('demo-dana', 'Missile Command', 11775, '2026-11-20');
    _rooms[club.id] = club;
  }

  void _requireSignIn() {
    if (_uid == null) throw RoomsException('Sign in first.');
  }

  _DemoRoom _room(String id) =>
      _rooms[id] ?? (throw RoomsException("That room doesn't exist anymore."));

  @override
  Future<void> restore() async {}

  @override
  Future<void> signIn() async {
    _uid = me;
    _notify();
  }

  @override
  Future<void> signOut() async {
    _uid = null;
    _notify();
  }

  @override
  Future<void> setPlayerName(String name) async {
    _requireSignIn();
    _name = name;
    for (final r in _rooms.values) {
      final m = r.members[me];
      if (m != null) r.members[me] = RoomMember(uid: me, name: name, role: m.role);
    }
    _notify();
  }

  bool _isMember(_DemoRoom r) => _uid != null && r.members.containsKey(_uid);

  @override
  Stream<List<RoomSummary>> rooms() => _watch(
        () => [
          for (final r in _rooms.values)
            if (_isMember(r)) r.summary,
        ],
      );

  @override
  Stream<List<RoomMember>> members(String roomId) => _watch(
        () => _rooms[roomId]?.members.values.toList() ?? const [],
      );

  @override
  Stream<List<SharedScore>> scores(String roomId) => _watch(
        () => [
          for (final s in _rooms[roomId]?.scores ?? const <_DemoScore>[])
            if (s.audience == null ||
                s.audience!.contains(_uid) ||
                s.score.uid == _uid)
              s.score,
        ],
      );

  String _newCode() => List.generate(
        RoomLimits.codeLength,
        (_) => roomCodeAlphabet[_random.nextInt(roomCodeAlphabet.length)],
      ).join();

  @override
  Future<RoomSummary> createRoom({
    required String name,
    required int color,
    RoomStyle style = RoomStyle.standard,
  }) async {
    _requireSignIn();
    if (_rooms.values.where(_isMember).length >= RoomLimits.maxRoomsPerPlayer) {
      throw RoomsException(
        "You're in ${RoomLimits.maxRoomsPerPlayer} rooms, the most allowed.",
      );
    }
    final room = _DemoRoom(
      id: 'room-${_nextId++}',
      name: name,
      color: color,
      ownerId: me,
      code: _newCode(),
    );
    room.style = style;
    room.members[me] = RoomMember(uid: me, name: _name ?? 'YOU', role: 'owner');
    _rooms[room.id] = room;
    _notify();
    return room.summary;
  }

  @override
  Future<String> joinRoom(String code) async {
    _requireSignIn();
    final clean = cleanRoomCode(code);
    final room = _rooms.values.where((r) => r.code == clean).firstOrNull;
    if (room == null) throw RoomsException("That code didn't match a room.");
    if (room.members.length >= RoomLimits.maxMembers) {
      throw RoomsException('That room is full.');
    }
    room.members[me] = RoomMember(uid: me, name: _name ?? 'YOU', role: 'member');
    _notify();
    return room.id;
  }

  @override
  Future<String> resetCode(String roomId) async {
    final r = _room(roomId);
    if (r.ownerId != _uid) throw RoomsException('Only the owner can do that.');
    r.code = _newCode();
    _notify();
    return r.code;
  }

  @override
  Future<void> updateRoom(
    String roomId, {
    required String name,
    required int color,
    RoomStyle style = RoomStyle.standard,
  }) async {
    final r = _room(roomId);
    if (r.ownerId != _uid) throw RoomsException('Only the owner can do that.');
    r
      ..name = name.trim()
      ..color = color
      ..style = style;
    _notify();
  }

  /// Tests only: become another player, to see what they see.
  Future<void> signInAs(String uid) async {
    _uid = uid;
    _notify();
  }

  /// Tests only: puts a pretend player in one of the rooms.
  void addSampleMember(String roomId, String uid, String name) {
    _room(roomId).members[uid] = RoomMember(uid: uid, name: name, role: 'member');
    _notify();
  }

  @override
  Future<void> transferAndLeave(String roomId, String newOwnerUid) async {
    final r = _room(roomId);
    if (r.ownerId != _uid) throw RoomsException('Only the owner can do that.');
    final heir = r.members[newOwnerUid];
    if (heir == null || newOwnerUid == _uid) {
      throw RoomsException('Pick a member of this room.');
    }
    r.ownerId = newOwnerUid;
    r.members[newOwnerUid] =
        RoomMember(uid: heir.uid, name: heir.name, role: 'owner');
    r.members.remove(_uid);
    r.scores.removeWhere((s) => s.score.uid == _uid);
    _notify();
  }

  @override
  Future<void> deleteRoom(String roomId) async {
    final r = _room(roomId);
    if (r.ownerId != _uid) throw RoomsException('Only the owner can do that.');
    _rooms.remove(roomId);
    _notify();
  }

  @override
  Future<void> leaveRoom(String roomId) async {
    final r = _room(roomId);
    if (r.ownerId == _uid && r.members.length > 1) {
      throw RoomsException(
          'Transfer ownership or delete the room before leaving.');
    }
    r.members.remove(_uid);
    r.scores.removeWhere((s) => s.score.uid == _uid);
    if (r.members.isEmpty) {
      _rooms.remove(roomId);
    } else if (r.ownerId == _uid) {
      final next = r.members.values.first;
      r.ownerId = next.uid;
      r.members[next.uid] = RoomMember(uid: next.uid, name: next.name, role: 'owner');
    }
    _notify();
  }

  @override
  Future<void> removeMember(String roomId, String memberUid) async {
    final r = _room(roomId);
    if (r.ownerId != _uid) throw RoomsException('Only the owner can do that.');
    r.members.remove(memberUid);
    r.scores.removeWhere((s) => s.score.uid == memberUid);
    _notify();
  }

  @override
  Future<void> shareScore(
    String roomId,
    ShareRequest request, {
    List<String>? audience,
  }) async {
    _requireSignIn();
    final r = _room(roomId);
    if (!_isMember(r)) throw RoomsException("You're not in that room.");
    r.scores.add(
      _DemoScore(
        SharedScore(
          id: 'score-${_nextId++}',
          uid: _uid!,
          gameKey: request.gameKey,
          gameTitle: request.gameTitle,
          systemName: request.systemName,
          systemKey: request.systemKey,
          score: request.score,
          achievedOn: request.achievedOn,
          mode: request.mode,
          difficulty: request.difficulty,
          artFile: request.artFile,
        ),
        audience,
      ),
    );
    _notify();
  }

  @override
  Future<void> unshareScore(String roomId, String scoreId) async {
    _room(roomId)
        .scores
        .removeWhere((s) => s.score.id == scoreId && s.score.uid == _uid);
    _notify();
  }

  @override
  Future<void> registerForPush() async {}

  @override
  Future<void> deleteAccount() async {
    for (final id in [
      for (final r in _rooms.values)
        if (_isMember(r)) r.id,
    ]) {
      // Rooms still owned are deleted for everyone, as on the server.
      if (_rooms[id]!.ownerId == _uid) {
        await deleteRoom(id);
      } else {
        await leaveRoom(id);
      }
    }
    _name = null;
    await signOut();
  }
}

class _DemoRoom {
  _DemoRoom({
    required this.id,
    required this.name,
    required this.color,
    required this.ownerId,
    required this.code,
  });

  final String id;
  String name;
  int color;
  RoomStyle style = RoomStyle.standard;
  String ownerId;
  String code;
  final Map<String, RoomMember> members = {};
  final List<_DemoScore> scores = [];

  RoomSummary get summary => RoomSummary(
        id: id,
        name: name,
        color: color,
        ownerId: ownerId,
        memberCount: members.length,
        code: code,
        style: style,
      );
}

class _DemoScore {
  _DemoScore(this.score, this.audience);

  final SharedScore score;
  final List<String>? audience;
}
