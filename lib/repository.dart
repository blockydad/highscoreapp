import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'db.dart';
import 'models.dart';
import 'seed_data.dart';
import 'services/media_paths.dart';
import 'services/twin_galaxies/tg_evidence.dart';
import 'services/twin_galaxies/tg_models.dart';

const int backupVersion = 2;

class AppRepository {
  AppRepository(this._db);

  final Database _db;

  Future<List<RetroSystem>> getSystems() async {
    final rows = await _db.query('systems', orderBy: 'name');
    return rows.map(RetroSystem.fromMap).toList();
  }

  Future<RetroSystem?> getSystem(int id) async {
    final rows = await _db.query('systems', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : RetroSystem.fromMap(rows.first);
  }

  /// Number of games on each system that has any.
  Future<Map<int, int>> gamesPerSystem() async {
    final rows = await _db.rawQuery(
      'SELECT system_id, COUNT(*) AS n FROM games GROUP BY system_id',
    );
    return {for (final r in rows) r['system_id'] as int: r['n'] as int};
  }

  Future<int> gameCount() async {
    final rows = await _db.rawQuery('SELECT COUNT(*) AS n FROM games');
    return rows.first['n'] as int;
  }

  /// Sets (or with null, clears) a system's custom logo.
  Future<void> setSystemLogo(int systemId, String? path) {
    return _db.update(
      'systems',
      {'custom_logo_path': path},
      where: 'id = ?',
      whereArgs: [systemId],
    );
  }

  /// Every score, with its game and system, oldest first (for stats).
  Future<List<ScoreEntry>> getAllScores() async {
    final rows = await _db.rawQuery('''
      SELECT s.id, s.game_id, s.score, s.mode_id, s.difficulty_id,
             s.played_on, s.controller,
             s.achieved_on, s.screenshot_path, s.created_at,
             m.label AS mode_label, d.label AS difficulty_label
      FROM high_scores s
      LEFT JOIN game_modes m ON m.id = s.mode_id
      LEFT JOIN game_difficulties d ON d.id = s.difficulty_id
      ORDER BY s.achieved_on, s.id
    ''');
    return rows.map(ScoreEntry.fromMap).toList();
  }

  Future<int> addGame({
    required int systemId,
    required String name,
    String? boxArtPath,
  }) {
    return _db.insert('games', {
      'system_id': systemId,
      'name': name,
      'box_art_path': boxArtPath,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Game>> getGames() async {
    final rows = await _db.query('games', orderBy: 'name');
    return rows.map(Game.fromMap).toList();
  }

  Future<Game?> getGame(int id) async {
    final rows = await _db.query('games', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Game.fromMap(rows.first);
  }

  Future<void> updateGame({
    required int id,
    required int systemId,
    required String name,
    String? boxArtPath,
  }) {
    return _db.update(
      'games',
      {'system_id': systemId, 'name': name, 'box_art_path': boxArtPath},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> setGameBoxArt(int gameId, String path) {
    return _db.update(
      'games',
      {'box_art_path': path},
      where: 'id = ?',
      whereArgs: [gameId],
    );
  }

  Future<void> deleteGame(int gameId) async {
    await _db.delete('high_scores', where: 'game_id = ?', whereArgs: [gameId]);
    await _db.delete('game_modes', where: 'game_id = ?', whereArgs: [gameId]);
    await _db.delete(
      'game_difficulties',
      where: 'game_id = ?',
      whereArgs: [gameId],
    );
    await _db.delete('tg_links', where: 'game_id = ?', whereArgs: [gameId]);
    await clearEvidenceAnswers(gameId);
    await _db.delete('games', where: 'id = ?', whereArgs: [gameId]);
  }

  /// The Twin Galaxies track linked to [gameId], if any.
  Future<TgLink?> getTgLink(int gameId) async {
    final rows = await _db.query(
      'tg_links',
      where: 'game_id = ?',
      whereArgs: [gameId],
    );
    return rows.isEmpty ? null : TgLink.fromMap(rows.first);
  }

  Future<void> setTgLink(TgLink link) => _db.insert(
        'tg_links',
        link.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  /// Unlinking also forgets that game's evidence-planner answers.
  Future<void> clearTgLink(int gameId) async {
    await _db.delete('tg_links', where: 'game_id = ?', whereArgs: [gameId]);
    await clearEvidenceAnswers(gameId);
  }

  Future<EvidenceAnswers?> getEvidenceAnswers(int gameId) async {
    final rows = await _db.query(
      'tg_evidence_answers',
      where: 'game_id = ?',
      whereArgs: [gameId],
    );
    if (rows.isEmpty) return null;
    final r = rows.first;
    Map<String, String> answers;
    try {
      answers = (jsonDecode(r['answers'] as String) as Map)
          .map((k, v) => MapEntry('$k', '$v'));
    } catch (_) {
      answers = {};
    }
    return EvidenceAnswers(
      gameId: gameId,
      variationId: r['variation_id'] as int,
      answers: answers,
      updatedAt: r['updated_at'] as String,
    );
  }

  Future<void> setEvidenceAnswers(
    int gameId,
    int variationId,
    Map<String, String> answers,
  ) =>
      _db.insert(
        'tg_evidence_answers',
        {
          'game_id': gameId,
          'variation_id': variationId,
          'answers': jsonEncode(answers),
          'updated_at': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  Future<void> clearEvidenceAnswers(int gameId) => _db.delete(
        'tg_evidence_answers',
        where: 'game_id = ?',
        whereArgs: [gameId],
      );

  /// Returns how many games' answers were deleted.
  Future<int> clearAllEvidenceAnswers() => _db.delete('tg_evidence_answers');

  /// A cached Twin Galaxies response no older than [maxAge], else null.
  Future<String?> tgCacheGet(String key, Duration maxAge, DateTime now) async {
    final rows = await _db.query(
      'tg_cache',
      where: 'cache_key = ?',
      whereArgs: [key],
    );
    if (rows.isEmpty) return null;
    final at = rows.first['fetched_at'] as int;
    if (now.millisecondsSinceEpoch - at > maxAge.inMilliseconds) return null;
    return rows.first['body'] as String;
  }

  Future<void> tgCachePut(String key, String body, DateTime now) async {
    await _db.insert(
      'tg_cache',
      {
        'cache_key': key,
        'body': body,
        'fetched_at': now.millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Drops cached responses older than [maxAge].
  Future<void> tgCachePrune(Duration maxAge, DateTime now) => _db.delete(
        'tg_cache',
        where: 'fetched_at < ?',
        whereArgs: [now.millisecondsSinceEpoch - maxAge.inMilliseconds],
      );

  Future<List<GameMode>> getModes(int gameId) async {
    final rows = await _db.query(
      'game_modes',
      where: 'game_id = ?',
      whereArgs: [gameId],
      orderBy: 'label',
    );
    return rows.map(GameMode.fromMap).toList();
  }

  Future<int> getOrCreateMode(int gameId, String label) async {
    final existing = await _db.query(
      'game_modes',
      where: 'game_id = ? AND label = ?',
      whereArgs: [gameId, label],
    );
    if (existing.isNotEmpty) return existing.first['id'] as int;
    return _db.insert('game_modes', {'game_id': gameId, 'label': label});
  }

  Future<List<GameDifficulty>> getDifficulties(int gameId) async {
    final rows = await _db.query(
      'game_difficulties',
      where: 'game_id = ?',
      whereArgs: [gameId],
      orderBy: 'label',
    );
    return rows.map(GameDifficulty.fromMap).toList();
  }

  Future<int> getOrCreateDifficulty(int gameId, String label) async {
    final existing = await _db.query(
      'game_difficulties',
      where: 'game_id = ? AND label = ?',
      whereArgs: [gameId, label],
    );
    if (existing.isNotEmpty) return existing.first['id'] as int;
    return _db.insert('game_difficulties', {'game_id': gameId, 'label': label});
  }

  Future<int> addScore({
    required int gameId,
    required int score,
    int? modeId,
    int? difficultyId,
    String? playedOn,
    String? controller,
    required String achievedOn,
    String? screenshotPath,
  }) {
    return _db.insert('high_scores', {
      'game_id': gameId,
      'score': score,
      'mode_id': modeId,
      'difficulty_id': difficultyId,
      'played_on': playedOn,
      'controller': controller,
      'achieved_on': achievedOn,
      'screenshot_path': screenshotPath,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<ScoreEntry>> getScores(int gameId) async {
    final rows = await _db.rawQuery(
      '''
      SELECT s.id, s.game_id, s.score, s.mode_id, s.difficulty_id,
             s.played_on, s.controller,
             s.achieved_on, s.screenshot_path, s.created_at,
             m.label AS mode_label, d.label AS difficulty_label
      FROM high_scores s
      LEFT JOIN game_modes m ON m.id = s.mode_id
      LEFT JOIN game_difficulties d ON d.id = s.difficulty_id
      WHERE s.game_id = ?
      ORDER BY s.score DESC, s.achieved_on DESC, s.id DESC
    ''',
      [gameId],
    );
    return rows.map(ScoreEntry.fromMap).toList();
  }

  Future<int?> bestScore(int gameId) async {
    final rows = await _db.rawQuery(
      'SELECT MAX(score) AS best FROM high_scores WHERE game_id = ?',
      [gameId],
    );
    final value = rows.first['best'];
    return value == null ? null : value as int;
  }

  Future<void> updateScore({
    required int id,
    required int score,
    int? modeId,
    int? difficultyId,
    String? playedOn,
    String? controller,
    required String achievedOn,
    String? screenshotPath,
  }) {
    return _db.update(
      'high_scores',
      {
        'score': score,
        'mode_id': modeId,
        'difficulty_id': difficultyId,
        'played_on': playedOn,
        'controller': controller,
        'achieved_on': achievedOn,
        'screenshot_path': screenshotPath,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteScore(int id) {
    return _db.delete('high_scores', where: 'id = ?', whereArgs: [id]);
  }

  /// Relative paths of every image the data references.
  Future<Set<String>> mediaPaths() async {
    final paths = <String>{};
    final games = await _db.query(
      'games',
      columns: ['box_art_path'],
      where: 'box_art_path IS NOT NULL',
    );
    final scores = await _db.query(
      'high_scores',
      columns: ['screenshot_path'],
      where: 'screenshot_path IS NOT NULL',
    );
    final logos = await _db.query(
      'systems',
      columns: ['custom_logo_path'],
      where: 'custom_logo_path IS NOT NULL',
    );
    for (final v in [
      ...games.map((r) => r['box_art_path']),
      ...scores.map((r) => r['screenshot_path']),
      ...logos.map((r) => r['custom_logo_path']),
    ]) {
      final rel = MediaPaths.toRelative(v as String?);
      if (rel != null) paths.add(rel);
    }
    return paths;
  }

  Future<Map<String, Object?>> exportBackup() async {
    final systems = await _db.query('systems');
    final games = await _db.query('games');
    final modes = await _db.query('game_modes');
    final difficulties = await _db.query('game_difficulties');
    final scores = await _db.query('high_scores');
    final tgLinks = await _db.query('tg_links');
    return {
      'version': backupVersion,
      'exported_at': DateTime.now().toIso8601String(),
      'systems': systems,
      'games': games,
      'game_modes': modes,
      'game_difficulties': difficulties,
      'high_scores': scores,
      'tg_links': tgLinks,
    };
  }

  /// Replaces all games and scores with the backup's. Systems are never
  /// deleted: backup systems are matched to this install's systems (by key,
  /// then by current or former name), so a backup made before a system was
  /// added or renamed still restores cleanly. Unknown systems are added.
  Future<void> importBackup(Map<String, Object?> data) async {
    List<Map<String, Object?>> rows(String table) {
      final v = data[table];
      if (v is! List) return const [];
      return v.map((r) => Map<String, Object?>.from(r as Map)).toList();
    }

    await _db.transaction((txn) async {
      await syncSeedSystems(txn);
      for (final table in [
        'tg_links',
        'high_scores',
        'game_difficulties',
        'game_modes',
        'games',
      ]) {
        await txn.delete(table);
      }

      final local = await txn.query('systems');
      int? findLocal(Map<String, Object?> sys) {
        final key = sys['seed_key'] as String?;
        final name = sys['name'] as String?;
        String? seedKey = key;
        if (seedKey != null) {
          for (final seed in seedSystems) {
            final merged = (seed['mergedKeys'] as List?) ?? const [];
            if (merged.contains(seedKey)) {
              seedKey = seed['key'] as String;
              break;
            }
          }
        }
        if (seedKey == null && name != null) {
          for (final seed in seedSystems) {
            final names = {
              seed['name'],
              ...((seed['aliases'] as List?) ?? const []),
            };
            if (names.contains(name)) {
              seedKey = seed['key'] as String;
              break;
            }
          }
        }
        for (final row in local) {
          if (seedKey != null && row['seed_key'] == seedKey) {
            return row['id'] as int;
          }
        }
        for (final row in local) {
          if (row['name'] == name) return row['id'] as int;
        }
        return null;
      }

      // Custom logos come from the backup: cleared first, so a restore
      // matches the backup exactly.
      await txn.update('systems', {'custom_logo_path': null});
      final systemIdMap = <Object?, int>{};
      for (final sys in rows('systems')) {
        final logo = MediaPaths.toRelative(sys['custom_logo_path'] as String?);
        var localId = findLocal(sys);
        if (localId == null) {
          final insert = Map<String, Object?>.from(sys)..remove('id');
          insert.putIfAbsent('accent_colors', () => '["#808080"]');
          insert.putIfAbsent('screenscraper_id', () => '');
          insert['custom_logo_path'] = logo;
          localId = await txn.insert('systems', insert);
        } else if (logo != null) {
          await txn.update(
            'systems',
            {'custom_logo_path': logo},
            where: 'id = ?',
            whereArgs: [localId],
          );
        }
        systemIdMap[sys['id']] = localId;
      }

      for (final game in rows('games')) {
        final mapped = systemIdMap[game['system_id']];
        if (mapped == null) continue;
        game['system_id'] = mapped;
        game['box_art_path'] = MediaPaths.toRelative(
          game['box_art_path'] as String?,
        );
        await txn.insert('games', game);
      }
      for (final table in ['game_modes', 'game_difficulties']) {
        for (final row in rows(table)) {
          await txn.insert(table, row);
        }
      }
      for (final score in rows('high_scores')) {
        score['screenshot_path'] = MediaPaths.toRelative(
          score['screenshot_path'] as String?,
        );
        await txn.insert('high_scores', score);
      }
      // Older backups have no tg_links; links to games not restored are skipped.
      final restoredGames = {
        for (final g in await txn.query('games', columns: ['id'])) g['id'],
      };
      for (final link in rows('tg_links')) {
        if (!restoredGames.contains(link['game_id'])) continue;
        try {
          await txn.insert(
            'tg_links',
            TgLink.fromMap(link).toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        } catch (_) {
          // A malformed link is dropped; the game and scores still restore.
        }
      }
    });
  }
}
