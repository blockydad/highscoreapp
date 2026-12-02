import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import 'seed_data.dart';

Future<Database> openAppDatabase() async {
  final dir = await getApplicationDocumentsDirectory();
  final path = p.join(dir.path, 'highscore.db');
  return openDatabase(
    path,
    version: 2,
    onCreate: (db, version) async {
      await db.execute('''
        CREATE TABLE systems (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL UNIQUE,
          accent_colors TEXT NOT NULL,
          screenscraper_id TEXT NOT NULL,
          image_asset TEXT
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
      final batch = db.batch();
      for (final s in seedSystems) {
        batch.insert('systems', {
          'name': s['name'],
          'accent_colors': jsonEncode(s['accentColors']),
          'screenscraper_id': s['screenscraperId'],
          'image_asset': s['imageAsset'],
        });
      }
      await batch.commit(noResult: true);
    },
    onUpgrade: (db, oldVersion, newVersion) async {
      if (oldVersion < 2) {
        await db.execute(
          'ALTER TABLE systems ADD COLUMN image_asset TEXT',
        );
      }
    },
  );
}
