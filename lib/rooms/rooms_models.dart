/// Plain data for Game Rooms. Nothing here holds an image: a shared score
/// carries only score fields and, at most, the file name of public box art
/// from the libretro-thumbnails collection, which each phone fetches itself.
library;

import '../services/libretro_boxart_service.dart';

/// The marquee colors a room can use, as ARGB ints.
const List<int> roomColors = [
  0xFF7FE3FF,
  0xFFFFB86B,
  0xFFB6F09C,
  0xFFFF8FB1,
  0xFFC9A7FF,
  0xFFF5F0DC,
];

/// Limits shared with the security rules and Cloud Functions.
class RoomLimits {
  static const int maxMembers = 25;
  static const int maxRoomsPerPlayer = 10;
  static const int maxRoomName = 30;
  static const int maxPlayerName = 10;
  static const int codeLength = 6;
}

/// A name plate font: its id (stored on the room) and the bundled family.
class PlateFont {
  const PlateFont(this.id, this.label, this.family);

  final String id;
  final String label;
  final String family;
}

/// Curated retro fonts for room name plates, all bundled (SIL OFL), so no
/// phone ever downloads anything to draw a plate.
const List<PlateFont> plateFonts = [
  PlateFont('righteous', 'Righteous', 'Righteous'),
  PlateFont('pressstart', 'Press Start', 'PlatePressStart'),
  PlateFont('bungee', 'Bungee', 'PlateBungee'),
  PlateFont('monoton', 'Monoton', 'PlateMonoton'),
  PlateFont('audiowide', 'Audiowide', 'PlateAudiowide'),
  PlateFont('orbitron', 'Orbitron', 'PlateOrbitron'),
  PlateFont('shrikhand', 'Shrikhand', 'PlateShrikhand'),
  PlateFont('pacifico', 'Pacifico', 'PlatePacifico'),
  PlateFont('blackops', 'Black Ops', 'PlateBlackOps'),
  PlateFont('silkscreen', 'Silkscreen', 'PlateSilkscreen'),
  PlateFont('russo', 'Russo One', 'PlateRusso'),
];

/// Name plate effects, drawn on each phone from the room's accent color.
const List<String> plateEffects = ['plain', 'outline', 'gradient', 'glow', 'chrome'];

PlateFont plateFontFor(String? id) =>
    plateFonts.firstWhere((f) => f.id == id, orElse: () => plateFonts.first);

/// How a room's name is drawn: a font and an effect. Only these two ids are
/// stored on the room, never an image.
class RoomStyle {
  const RoomStyle({this.font = 'righteous', this.effect = 'plain'});

  static const standard = RoomStyle();

  final String font;
  final String effect;

  /// Unknown ids (from a newer app) fall back to the defaults.
  RoomStyle get safe => RoomStyle(
        font: plateFonts.any((f) => f.id == font) ? font : 'righteous',
        effect: plateEffects.contains(effect) ? effect : 'plain',
      );
}

class RoomSummary {
  const RoomSummary({
    required this.id,
    required this.name,
    required this.color,
    required this.ownerId,
    required this.memberCount,
    this.code,
    this.style = RoomStyle.standard,
  });

  /// The name plate's font and effect.
  final RoomStyle style;

  final String id;
  final String name;
  final int color;
  final String ownerId;
  final int memberCount;

  /// The invite code; only the owner and members can see it.
  final String? code;

  bool isOwner(String uid) => ownerId == uid;
}

class RoomMember {
  const RoomMember({
    required this.uid,
    required this.name,
    required this.role,
  });

  final String uid;

  /// Short arcade-style name shown on high score tables.
  final String name;

  /// 'owner' or 'member'.
  final String role;

  bool get isOwner => role == 'owner';
}

/// A score someone shared to a room.
class SharedScore {
  const SharedScore({
    required this.id,
    required this.uid,
    required this.gameKey,
    required this.gameTitle,
    required this.systemName,
    required this.score,
    required this.achievedOn,
    this.systemKey,
    this.mode,
    this.difficulty,
    this.artFile,
  });

  final String id;
  /// Who shared it; their name comes from the room's member list, so a
  /// rename shows everywhere at once.
  final String uid;

  /// Lines up the same game across players: system key plus a normalized
  /// title, so "Ms. Pac-Man" and "Ms Pacman" land on one board.
  final String gameKey;
  final String gameTitle;
  final String systemName;
  final String? systemKey;
  final int score;
  final String achievedOn;
  final String? mode;
  final String? difficulty;

  /// A file name in libretro-thumbnails' Named_Boxarts folder, never a path
  /// or URL, and never a user's own image.
  final String? artFile;

  /// Scores with different modes or difficulties go on separate tables.
  String get boardKey =>
      '$gameKey|${labelKey(mode)}|${labelKey(difficulty)}';
}

/// What the share sheet sends. Built from an explicit field list so nothing
/// else on the local score, such as its screenshot, can ride along.
class ShareRequest {
  const ShareRequest({
    required this.gameKey,
    required this.gameTitle,
    required this.systemName,
    required this.score,
    required this.achievedOn,
    this.systemKey,
    this.mode,
    this.difficulty,
    this.artFile,
  });

  final String gameKey;
  final String gameTitle;
  final String systemName;
  final String? systemKey;
  final int score;
  final String achievedOn;
  final String? mode;
  final String? difficulty;
  final String? artFile;
}

/// One table on a room's Boards tab: each player's best on one game, mode
/// and difficulty, highest first.
class Board {
  Board(this.key, this.entries);

  final String key;
  final List<SharedScore> entries;

  SharedScore get top => entries.first;

  String get gameTitle => top.gameTitle;
  String get systemName => top.systemName;
  String? get mode => top.mode;
  String? get difficulty => top.difficulty;
  String? get artFile =>
      entries.map((e) => e.artFile).firstWhere((a) => a != null, orElse: () => null);

  /// Groups [scores] into boards, keeping each player's best per board.
  /// Boards whose latest score is newest come first.
  static List<Board> fromScores(List<SharedScore> scores) {
    final best = <String, Map<String, SharedScore>>{};
    final latest = <String, String>{};
    for (final s in scores) {
      final byPlayer = best.putIfAbsent(s.boardKey, () => {});
      final prev = byPlayer[s.uid];
      if (prev == null || s.score > prev.score) byPlayer[s.uid] = s;
      final l = latest[s.boardKey];
      if (l == null || s.achievedOn.compareTo(l) > 0) {
        latest[s.boardKey] = s.achievedOn;
      }
    }
    final boards = [
      for (final e in best.entries)
        Board(e.key, e.value.values.toList()
          ..sort((a, b) => b.score.compareTo(a.score))),
    ];
    boards.sort((a, b) => latest[b.key]!.compareTo(latest[a.key]!));
    return boards;
  }
}

/// Normalizes a game title for matching across players: case, punctuation,
/// "(USA)"-style tags, "Title, The" and "2" vs "II" don't matter.
String gameKeyFor(String? systemKey, String systemName, String title) =>
    '${_systemPart(systemKey, systemName)}:'
    '${LibretroBoxArtService.normalize(title)}';

/// The key for a game whose box art matched [artFile] in libretro's
/// collection: that official name, so "SF2", "Street Fighter 2" and
/// "Street Fighter II" all land on one board when the art lookup finds them.
String gameKeyForArt(String? systemKey, String systemName, String artFile) =>
    '${_systemPart(systemKey, systemName)}:'
    '${LibretroBoxArtService.normalize(artFile)}';

String _systemPart(String? systemKey, String systemName) =>
    (systemKey ?? systemName.toLowerCase())
        .replaceAll(RegExp(r'[^a-z0-9-]'), '');

/// Modes and difficulties match ignoring case, spaces and punctuation, so
/// "Hard", "hard" and "HARD " share a board.
String labelKey(String? label) =>
    (label ?? '').toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

/// Room codes: 6 characters from an alphabet without look-alikes (no 0/O,
/// 1/I/L), shown as two groups of three.
const String roomCodeAlphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

String formatRoomCode(String code) =>
    code.length == 6 ? '${code.substring(0, 3)}-${code.substring(3)}' : code;

/// Upper-cases and strips everything but code characters.
String cleanRoomCode(String input) => input
    .toUpperCase()
    .split('')
    .where((c) => roomCodeAlphabet.contains(c))
    .join();
