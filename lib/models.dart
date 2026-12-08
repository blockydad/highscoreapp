import 'dart:convert';

class RetroSystem {
  RetroSystem({
    required this.id,
    required this.name,
    required this.accentColors,
    required this.screenscraperId,
    this.imageAsset,
    this.customLogoPath,
    this.seedKey,
  });

  final int id;
  final String name;
  final List<String> accentColors;
  final String screenscraperId;
  final String? imageAsset;

  /// The user's own logo for this system (premium), as a relative media path.
  final String? customLogoPath;

  /// Stable id of a built-in system (see seed_data.dart).
  final String? seedKey;

  factory RetroSystem.fromMap(Map<String, Object?> m) => RetroSystem(
        id: m['id'] as int,
        name: m['name'] as String,
        accentColors:
            (jsonDecode(m['accent_colors'] as String) as List<dynamic>)
                .map((e) => e as String)
                .toList(),
        screenscraperId: m['screenscraper_id'] as String,
        imageAsset: m['image_asset'] as String?,
        customLogoPath: m['custom_logo_path'] as String?,
        seedKey: m['seed_key'] as String?,
      );
}

class Game {
  Game({
    required this.id,
    required this.systemId,
    required this.name,
    this.boxArtPath,
    required this.createdAt,
  });

  final int id;
  final int systemId;
  final String name;
  final String? boxArtPath;
  final String createdAt;

  factory Game.fromMap(Map<String, Object?> m) => Game(
        id: m['id'] as int,
        systemId: m['system_id'] as int,
        name: m['name'] as String,
        boxArtPath: m['box_art_path'] as String?,
        createdAt: m['created_at'] as String,
      );
}

class GameMode {
  GameMode({required this.id, required this.gameId, required this.label});

  final int id;
  final int gameId;
  final String label;

  factory GameMode.fromMap(Map<String, Object?> m) => GameMode(
        id: m['id'] as int,
        gameId: m['game_id'] as int,
        label: m['label'] as String,
      );
}

class GameDifficulty {
  GameDifficulty({required this.id, required this.gameId, required this.label});

  final int id;
  final int gameId;
  final String label;

  factory GameDifficulty.fromMap(Map<String, Object?> m) => GameDifficulty(
        id: m['id'] as int,
        gameId: m['game_id'] as int,
        label: m['label'] as String,
      );
}

/// Where a score was played. [key] is what's stored, so labels can change.
enum PlayedOn {
  original('original', 'Original hardware'),
  fpga('fpga', 'FPGA'),
  emulation('emulation', 'Emulation'),
  compilation('compilation', 'Compilation');

  const PlayedOn(this.key, this.label);
  final String key;
  final String label;

  static PlayedOn? fromKey(String? key) {
    for (final p in values) {
      if (p.key == key) return p;
    }
    return null;
  }
}

class ScoreEntry {
  ScoreEntry({
    required this.id,
    required this.gameId,
    required this.score,
    this.modeId,
    this.difficultyId,
    this.playedOn,
    this.controller,
    required this.achievedOn,
    this.screenshotPath,
    required this.createdAt,
    this.modeLabel,
    this.difficultyLabel,
  });

  final int id;
  final int gameId;
  final int score;
  final int? modeId;
  final int? difficultyId;

  /// A [PlayedOn] key, or null when not recorded.
  final String? playedOn;

  /// Free text, e.g. "Wico Bat Handle".
  final String? controller;
  final String achievedOn;
  final String? screenshotPath;
  final String createdAt;
  final String? modeLabel;
  final String? difficultyLabel;

  factory ScoreEntry.fromMap(Map<String, Object?> m) => ScoreEntry(
        id: m['id'] as int,
        gameId: m['game_id'] as int,
        score: m['score'] as int,
        modeId: m['mode_id'] as int?,
        difficultyId: m['difficulty_id'] as int?,
        playedOn: m['played_on'] as String?,
        controller: m['controller'] as String?,
        achievedOn: m['achieved_on'] as String,
        screenshotPath: m['screenshot_path'] as String?,
        createdAt: m['created_at'] as String,
        modeLabel: m['mode_label'] as String?,
        difficultyLabel: m['difficulty_label'] as String?,
      );

  String? get playedOnLabel => PlayedOn.fromKey(playedOn)?.label;
}
