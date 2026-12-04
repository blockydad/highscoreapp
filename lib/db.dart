import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import 'seed_data.dart';
import 'services/media_paths.dart';

const int schemaVersion = 3;

Future<Database> openAppDatabase() async {
  final dir = await getApplicationDocumentsDirectory();
  return openAppDatabaseAt(p.join(dir.path, 'highscore.db'));
}

/// Opens (creating or upgrading as needed) the database at [path]. Tests pass
/// an ffi [factory]; the app uses the default sqflite one.
Future<Database> openAppDatabaseAt(
  String path, {
  DatabaseFactory? factory,
}) {
  final options = OpenDatabaseOptions(
    version: schemaVersion,
    onCreate: (db, version) => createSchema(db),
    onUpgrade: upgradeSchema,
    onOpen: syncSeedSystems,
  );
  return (factory ?? databaseFactory).openDatabase(path, options: options);
}

Future<void> createSchema(DatabaseExecutor db) async {
  await db.execute('''
    CREATE TABLE systems (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL UNIQUE,
      accent_colors TEXT NOT NULL,
      screenscraper_id TEXT NOT NULL,
      image_asset TEXT,
      seed_key TEXT UNIQUE
    )
  ''');
  await db.execute('''
    CREATE TABLE games (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      system_id INTEGER NOT NULL,
      name TEXT NOT NULL,
      box_art_path TEXT,
      created_at TEXT NOT NULL
    )
  ''');
  await db.execute('''
    CREATE TABLE game_modes (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      game_id INTEGER NOT NULL,
      label TEXT NOT NULL,
      UNIQUE (game_id, label)
    )
  ''');
  await db.execute('''
    CREATE TABLE game_difficulties (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      game_id INTEGER NOT NULL,
      label TEXT NOT NULL,
      UNIQUE (game_id, label)
    )
  ''');
  await db.execute('''
    CREATE TABLE high_scores (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      game_id INTEGER NOT NULL,
      score INTEGER NOT NULL,
      mode_id INTEGER,
      difficulty_id INTEGER,
      achieved_on TEXT NOT NULL,
      screenshot_path TEXT,
      created_at TEXT NOT NULL
    )
  ''');
}

Future<void> upgradeSchema(Database db, int oldVersion, int newVersion) async {
  if (oldVersion < 2) {
    await db.execute('ALTER TABLE systems ADD COLUMN image_asset TEXT');
  }
  if (oldVersion < 3) {
    // SQLite can't add a UNIQUE column directly; add it plus a unique index.
    await db.execute('ALTER TABLE systems ADD COLUMN seed_key TEXT');
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS systems_seed_key ON systems(seed_key)',
    );
    await relativizeMediaPaths(db);
  }
}

/// Rewrites absolute image paths (from older builds) to the relative form.
Future<void> relativizeMediaPaths(DatabaseExecutor db) async {
  for (final (table, column) in [
    ('games', 'box_art_path'),
    ('high_scores', 'screenshot_path'),
  ]) {
    final rows = await db.query(
      table,
      columns: ['id', column],
      where: '$column IS NOT NULL',
    );
    for (final row in rows) {
      final old = row[column] as String;
      final rel = MediaPaths.toRelative(old);
      if (rel != old) {
        await db.update(
          table,
          {column: rel},
          where: 'id = ?',
          whereArgs: [row['id']],
        );
      }
    }
  }
}

/// Makes the systems table match [seedSystems] without touching games or
/// scores: updates renamed or recolored systems in place (matched by key, then
/// by current or former name) and inserts any that are missing. Runs on
/// every open, so app updates that add or rename systems reach existing users.
Future<void> syncSeedSystems(DatabaseExecutor db) async {
  final existing = await db.query('systems');
  for (final seed in seedSystems) {
    final key = seed['key'] as String;
    final names = <String>{
      seed['name'] as String,
      ...((seed['aliases'] as List?)?.cast<String>() ?? const []),
    };
    Map<String, Object?>? match;
    for (final row in existing) {
      if (row['seed_key'] == key) {
        match = row;
        break;
      }
    }
    if (match == null) {
      for (final row in existing) {
        if (row['seed_key'] == null && names.contains(row['name'])) {
          match = row;
          break;
        }
      }
    }
    final values = {
      'name': seed['name'],
      'accent_colors': jsonEncode(seed['accentColors']),
      'screenscraper_id': seed['screenscraperId'],
      'image_asset': seed['imageAsset'],
      'seed_key': key,
    };
    if (match == null) {
      await db.insert(
        'systems',
        values,
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    } else {
      final changed = values.entries.any((e) => match![e.key] != e.value);
      if (changed) {
        await db.update(
          'systems',
          values,
          where: 'id = ?',
          whereArgs: [match['id']],
        );
      }
    }
  }
}
