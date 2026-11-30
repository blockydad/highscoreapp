import 'package:sqflite/sqflite.dart';

import 'models.dart';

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
    await _db.delete('game_difficulties', where: 'game_id = ?', whereArgs: [gameId]);
    await _db.delete('games', where: 'id = ?', whereArgs: [gameId]);
  }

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
    required String achievedOn,
    String? screenshotPath,
  }) {
    return _db.insert('high_scores', {
      'game_id': gameId,
      'score': score,
      'mode_id': modeId,
      'difficulty_id': difficultyId,
      'achieved_on': achievedOn,
      'screenshot_path': screenshotPath,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<ScoreEntry>> getScores(int gameId) async {
    final rows = await _db.rawQuery('''
      SELECT s.id, s.game_id, s.score, s.mode_id, s.difficulty_id,
             s.achieved_on, s.screenshot_path, s.created_at,
             m.label AS mode_label, d.label AS difficulty_label
      FROM high_scores s
      LEFT JOIN game_modes m ON m.id = s.mode_id
      LEFT JOIN game_difficulties d ON d.id = s.difficulty_id
      WHERE s.game_id = ?
      ORDER BY s.score DESC, s.achieved_on DESC, s.id DESC
    ''', [gameId]);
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

  Future<void> deleteScore(int id) {
    return _db.delete('high_scores', where: 'id = ?', whereArgs: [id]);
  }

  Future<Map<String, Object?>> exportBackup() async {
    final systems = await _db.query('systems');
    final games = await _db.query('games');
    final modes = await _db.query('game_modes');
    final difficulties = await _db.query('game_difficulties');
    final scores = await _db.query('high_scores');
    return {
      'version': 1,
      'exported_at': DateTime.now().toIso8601String(),
      'systems': systems,
      'games': games,
      'game_modes': modes,
      'game_difficulties': difficulties,
      'high_scores': scores,
    };
  }

  Future<void> importBackup(Map<String, Object?> data) async {
    await _db.transaction((txn) async {
      for (final table in [
        'high_scores',
        'game_difficulties',
        'game_modes',
        'games',
        'systems',
      ]) {
        await txn.delete(table);
      }
      final tables = [
        'systems',
        'games',
        'game_modes',
        'game_difficulties',
        'high_scores',
      ];
      for (final table in tables) {
        final rows = data[table];
        if (rows is List) {
          for (final row in rows) {
            await txn.insert(
              table,
              Map<String, Object?>.from(row as Map),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        }
      }
    });
  }
}
