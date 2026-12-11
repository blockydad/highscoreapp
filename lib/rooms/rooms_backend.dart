import 'rooms_models.dart';

/// Everything Game Rooms needs from a server. [FirebaseRoomsBackend] is the
/// real one; [DemoRoomsBackend] keeps sample rooms in memory so the screens
/// can be tried before Firebase is set up, and backs the widget tests.
abstract class RoomsBackend {
  /// True for the in-memory sample backend.
  bool get isDemo;

  /// The signed-in player's id, or null when signed out.
  String? get uid;

  /// The player's short name for high score tables, once chosen.
  String? get playerName;

  /// Loads the player's details when already signed in from an earlier
  /// run. Called when Game Rooms opens, never at app start.
  Future<void> restore();

  /// Signs in with Google. Throws [RoomsException] with a friendly message.
  Future<void> signIn();

  Future<void> signOut();

  Future<void> setPlayerName(String name);

  Stream<List<RoomSummary>> rooms();

  Stream<List<RoomMember>> members(String roomId);

  /// Scores in [roomId] that the player is allowed to see.
  Stream<List<SharedScore>> scores(String roomId);

  Future<RoomSummary> createRoom({
    required String name,
    required int color,
    RoomStyle style = RoomStyle.standard,
  });

  /// Joins the room with invite [code]. Returns its id.
  Future<String> joinRoom(String code);

  /// Owner only: replaces the invite code. Returns the new code.
  Future<String> resetCode(String roomId);

  /// Owner only: make [newOwnerUid] the owner, then leave the room.
  Future<void> transferAndLeave(String roomId, String newOwnerUid);

  /// Owner only: delete the room and everything shared in it.
  Future<void> deleteRoom(String roomId);

  /// Owner only: rename the room or change its marquee color.
  Future<void> updateRoom(
    String roomId, {
    required String name,
    required int color,
    RoomStyle style = RoomStyle.standard,
  });

  Future<void> leaveRoom(String roomId);

  /// Owner only.
  Future<void> removeMember(String roomId, String memberUid);

  /// Shares a score. [audience] null means the whole room; otherwise only
  /// those members (the sharer always sees their own scores).
  Future<void> shareScore(
    String roomId,
    ShareRequest request, {
    List<String>? audience,
  });

  /// Removes one of the player's own shared scores.
  Future<void> unshareScore(String roomId, String scoreId);

  /// Asks for notification permission and saves this phone's push token.
  Future<void> registerForPush();

  /// Deletes the Game Rooms account: memberships, shared scores and the
  /// sign-in. Rooms the player still owns are deleted for all members, who
  /// are notified. The local journal is untouched.
  Future<void> deleteAccount();
}

class RoomsException implements Exception {
  RoomsException(this.message);

  final String message;

  @override
  String toString() => message;
}
