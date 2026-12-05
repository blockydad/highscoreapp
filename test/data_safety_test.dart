import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highscoreapp/db.dart';
import 'package:highscoreapp/repository.dart';
import 'package:highscoreapp/seed_data.dart';
import 'package:highscoreapp/services/backup_service.dart';
import 'package:highscoreapp/services/media_paths.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

late Directory tmp;
final factory = databaseFactoryFfi;

Future<Database> openFresh(String name) =>
    openAppDatabaseAt(p.join(tmp.path, name), factory: factory);

/// Builds a database the way the v1 or v2 alpha builds left it.
Future<void> createLegacyDb(String path, int version) async {
  final db = await factory.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: version,
      onCreate: (db, _) async {
        await db.execute('''CREATE TABLE systems (
          id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL UNIQUE,
          accent_colors TEXT NOT NULL, screenscraper_id TEXT NOT NULL
          ${version >= 2 ? ', image_asset TEXT' : ''})''');
        await db.execute(
          '''CREATE TABLE games (id INTEGER PRIMARY KEY AUTOINCREMENT,
          system_id INTEGER NOT NULL, name TEXT NOT NULL, box_art_path TEXT,
          created_at TEXT NOT NULL)''',
        );
        await db.execute(
          '''CREATE TABLE game_modes (id INTEGER PRIMARY KEY AUTOINCREMENT,
          game_id INTEGER NOT NULL, label TEXT NOT NULL, UNIQUE (game_id, label))''',
        );
        await db.execute(
          '''CREATE TABLE game_difficulties (id INTEGER PRIMARY KEY AUTOINCREMENT,
          game_id INTEGER NOT NULL, label TEXT NOT NULL, UNIQUE (game_id, label))''',
        );
        await db.execute(
          '''CREATE TABLE high_scores (id INTEGER PRIMARY KEY AUTOINCREMENT,
          game_id INTEGER NOT NULL, score INTEGER NOT NULL, mode_id INTEGER,
          difficulty_id INTEGER, achieved_on TEXT NOT NULL, screenshot_path TEXT,
          created_at TEXT NOT NULL)''',
        );
        for (final name in [
          'Atari 2600',
          'Apple II Computers',
          'Acorn Computers',
        ]) {
          await db.insert('systems', {
            'name': name,
            'accent_colors': '["#000000"]',
            'screenscraper_id': '1',
          });
        }
        await db.insert('games', {
          'system_id': 2,
          'name': 'Lode Runner',
          'box_art_path':
              '/var/mobile/Containers/Data/Application/OLD-UUID/Documents/boxart/1.jpg',
          'created_at': '2026-11-30',
        });
        await db.insert('high_scores', {
          'game_id': 1,
          'score': 12345,
          'achieved_on': '2026-11-30',
          'screenshot_path':
              '/data/user/0/com.blockydad.highscoreapp/app_flutter/screenshots/2.jpg',
          'created_at': '2026-11-30',
        });
      },
    ),
  );
  await db.close();
}

void main() {
  sqfliteFfiInit();

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('highscore_test');
    MediaPaths.setBaseForTesting(p.join(tmp.path, 'docs'));
  });
  tearDown(() async {
    MediaPaths.setBaseForTesting(null);
    await tmp.delete(recursive: true);
  });

  group('MediaPaths', () {
    test('toRelative handles relative, legacy absolute and foreign paths', () {
      expect(MediaPaths.toRelative('boxart/a.jpg'), 'boxart/a.jpg');
      expect(
        MediaPaths.toRelative('/old/container/Documents/screenshots/b.jpg'),
        'screenshots/b.jpg',
      );
      expect(MediaPaths.toRelative(r'C:\x\boxart\c.png'), 'boxart/c.png');
      expect(MediaPaths.toRelative('/tmp/elsewhere/d.jpg'), isNull);
      expect(MediaPaths.toRelative(null), isNull);
    });

    test('resolve joins onto the current documents directory', () {
      expect(
        MediaPaths.resolve('/old/Documents/boxart/a.jpg'),
        p.join(tmp.path, 'docs', 'boxart', 'a.jpg'),
      );
    });
  });

  group('database', () {
    test('fresh install seeds every system, including Arcade', () async {
      final db = await openFresh('fresh.db');
      final systems = await AppRepository(db).getSystems();
      expect(systems.length, seedSystems.length);
      final arcade = systems.singleWhere((s) => s.name == 'Arcade');
      expect(arcade.accentColors, ['#FF2E88', '#00F0FF', '#F5FF00']);
      await db.close();
    });

    test('reopening does not duplicate systems', () async {
      var db = await openFresh('reopen.db');
      await db.close();
      db = await openFresh('reopen.db');
      expect(
        await AppRepository(db).getSystems(),
        hasLength(seedSystems.length),
      );
      await db.close();
    });

    for (final version in [1, 2]) {
      test('upgrading a v$version install keeps data, applies renames, '
          'adds new systems and relativizes image paths', () async {
        final path = p.join(tmp.path, 'v$version.db');
        await createLegacyDb(path, version);
        final db = await openAppDatabaseAt(path, factory: factory);
        final repo = AppRepository(db);

        final systems = await repo.getSystems();
        expect(systems.length, seedSystems.length);
        final names = systems.map((s) => s.name).toSet();
        expect(
          names,
          containsAll(['Apple II', 'BBC Micro (Acorn)', 'Arcade', 'DOS']),
        );
        expect(names, isNot(contains('Apple II Computers')));
        expect(names, isNot(contains('Acorn Computers')));

        // The game still points at the same (renamed) system row.
        final game = (await repo.getGames()).single;
        expect((await repo.getSystem(game.systemId))!.name, 'Apple II');
        expect(game.boxArtPath, 'boxart/1.jpg');
        expect(
          (await repo.getScores(game.id)).single.screenshotPath,
          'screenshots/2.jpg',
        );
        await db.close();
      });
    }
  });

  group('backup', () {
    Future<AppRepository> seededRepo(String name) async {
      final repo = AppRepository(await openFresh(name));
      final systems = await repo.getSystems();
      final c64 = systems.singleWhere((s) => s.name == 'Commodore 64');
      final gameId = await repo.addGame(
        systemId: c64.id,
        name: 'Impossible Mission',
        boxArtPath: 'boxart/im.jpg',
      );
      final mode = await repo.getOrCreateMode(gameId, 'Standard');
      await repo.addScore(
        gameId: gameId,
        score: 98765,
        modeId: mode,
        achievedOn: '2026-12-01',
        screenshotPath: 'screenshots/im.jpg',
      );
      return repo;
    }

    test('zip round trip restores data and images on a new device', () async {
      final repo = await seededRepo('a.db');
      for (final rel in ['boxart/im.jpg', 'screenshots/im.jpg']) {
        final f = File(MediaPaths.resolve(rel)!);
        await f.parent.create(recursive: true);
        await f.writeAsBytes([1, 2, 3, rel.length]);
      }
      final zip = await BackupService(repo).exportTo(p.join(tmp.path, 'b.zip'));
      final entries = ZipDecoder()
          .decodeBytes(await zip.readAsBytes())
          .files
          .map((f) => f.name)
          .toSet();
      expect(entries, {'backup.json', 'boxart/im.jpg', 'screenshots/im.jpg'});

      // "New phone": different documents directory, empty database.
      MediaPaths.setBaseForTesting(p.join(tmp.path, 'docs2'));
      final other = AppRepository(await openFresh('other.db'));
      final restored = await BackupService(other).importFrom(zip.path);
      expect(restored, 2);
      final game = (await other.getGames()).single;
      expect(game.name, 'Impossible Mission');
      expect((await other.getSystem(game.systemId))!.name, 'Commodore 64');
      final score = (await other.getScores(game.id)).single;
      expect(score.score, 98765);
      expect(score.modeLabel, 'Standard');
      expect(MediaPaths.existingFile(game.boxArtPath), isNotNull);
      expect(MediaPaths.existingFile(score.screenshotPath), isNotNull);
    });

    test(
      'importing an old backup keeps newer systems and maps renamed ones',
      () async {
        final repo = AppRepository(await openFresh('c.db'));
        // A v1 JSON backup from the alpha: old system names and ids, absolute paths.
        final legacy = {
          'version': 1,
          'systems': [
            {
              'id': 7,
              'name': 'Apple II Computers',
              'accent_colors': '["#000000"]',
              'screenscraper_id': '86',
            },
            {
              'id': 9,
              'name': 'My Homebrew Console',
              'accent_colors': '["#123456"]',
              'screenscraper_id': '0',
            },
          ],
          'games': [
            {
              'id': 1,
              'system_id': 7,
              'name': 'Choplifter',
              'box_art_path': '/old/Documents/boxart/c.jpg',
              'created_at': 'x',
            },
            {
              'id': 2,
              'system_id': 9,
              'name': 'Homebrew Game',
              'box_art_path': null,
              'created_at': 'x',
            },
          ],
          'game_modes': [],
          'game_difficulties': [],
          'high_scores': [
            {
              'id': 1,
              'game_id': 1,
              'score': 500,
              'mode_id': null,
              'difficulty_id': null,
              'achieved_on': '2026-11-30',
              'screenshot_path': null,
              'created_at': 'x',
            },
          ],
        };
        final file = File(p.join(tmp.path, 'old.json'))
          ..writeAsStringSync(jsonEncode(legacy));
        await BackupService(repo).importFrom(file.path);

        final systems = await repo.getSystems();
        expect(systems.length, seedSystems.length + 1);
        expect(
          systems.map((s) => s.name),
          containsAll(['Arcade', 'My Homebrew Console']),
        );
        final games = await repo.getGames();
        final chop = games.singleWhere((g) => g.name == 'Choplifter');
        expect((await repo.getSystem(chop.systemId))!.name, 'Apple II');
        expect(chop.boxArtPath, 'boxart/c.jpg');
        final home = games.singleWhere((g) => g.name == 'Homebrew Game');
        expect(
          (await repo.getSystem(home.systemId))!.name,
          'My Homebrew Console',
        );
        expect((await repo.getScores(chop.id)).single.score, 500);
      },
    );

    test('zip entries outside the media folders are ignored', () async {
      final repo = AppRepository(await openFresh('d.db'));
      final data = await repo.exportBackup();
      final archive = Archive()
        ..addFile(
          ArchiveFile.bytes('backup.json', utf8.encode(jsonEncode(data))),
        )
        ..addFile(ArchiveFile.bytes('../evil.txt', [1]))
        ..addFile(ArchiveFile.bytes('boxart/../../evil2.txt', [1]));
      final zip = File(p.join(tmp.path, 'evil.zip'))
        ..writeAsBytesSync(ZipEncoder().encodeBytes(archive));
      expect(await BackupService(repo).importFrom(zip.path), 0);
      expect(File(p.join(tmp.path, 'evil.txt')).existsSync(), isFalse);
    });

    test(
      'IBM PC and MS-DOS fold into DOS on update, keeping every game',
      () async {
        final path = p.join(tmp.path, 'dos.db');
        var db = await openAppDatabaseAt(path, factory: factory);
        // Make it look like a build from before the merge.
        await db.delete('systems', where: 'seed_key = ?', whereArgs: ['dos']);
        final ibm = await db.insert('systems', {
          'name': 'IBM PC',
          'accent_colors': '["#F5F5F5"]',
          'screenscraper_id': '135',
          'seed_key': 'ibm-pc',
        });
        final msdos = await db.insert('systems', {
          'name': 'MS-DOS',
          'accent_colors': '["#D42B2B"]',
          'screenscraper_id': '135',
          'seed_key': 'ms-dos',
        });
        for (final (sys, name) in [
          (ibm, 'Alley Cat'),
          (msdos, 'Commander Keen'),
        ]) {
          final g = await db.insert('games', {
            'system_id': sys,
            'name': name,
            'created_at': 'x',
          });
          await db.insert('high_scores', {
            'game_id': g,
            'score': 100,
            'achieved_on': '2026-12-04',
            'created_at': 'x',
          });
        }
        await db.close();

        db = await openAppDatabaseAt(path, factory: factory);
        final repo = AppRepository(db);
        final systems = await repo.getSystems();
        expect(systems.length, seedSystems.length);
        expect(systems.map((s) => s.name), isNot(contains('IBM PC')));
        expect(systems.map((s) => s.name), isNot(contains('MS-DOS')));
        final dos = systems.singleWhere((s) => s.name == 'DOS');
        final games = await repo.getGames();
        expect(
          games.map((g) => g.name),
          containsAll(['Alley Cat', 'Commander Keen']),
        );
        for (final g in games) {
          expect(g.systemId, dos.id);
          expect((await repo.getScores(g.id)).single.score, 100);
        }
      },
    );

    test('a backup made before the DOS merge restores into DOS', () async {
      final repo = AppRepository(await openFresh('e.db'));
      final backup = {
        'version': 2,
        'systems': [
          {
            'id': 21,
            'name': 'IBM PC',
            'accent_colors': '["#F5F5F5"]',
            'screenscraper_id': '135',
            'seed_key': 'ibm-pc',
          },
          {
            'id': 30,
            'name': 'MS-DOS',
            'accent_colors': '["#D42B2B"]',
            'screenscraper_id': '135',
            'seed_key': 'ms-dos',
          },
        ],
        'games': [
          {
            'id': 1,
            'system_id': 21,
            'name': 'Alley Cat',
            'box_art_path': null,
            'created_at': 'x',
          },
          {
            'id': 2,
            'system_id': 30,
            'name': 'Doom',
            'box_art_path': null,
            'created_at': 'x',
          },
        ],
        'game_modes': [],
        'game_difficulties': [],
        'high_scores': [],
      };
      final file = File(p.join(tmp.path, 'dos.json'))
        ..writeAsStringSync(jsonEncode(backup));
      await BackupService(repo).importFrom(file.path);
      final systems = await repo.getSystems();
      expect(systems.length, seedSystems.length);
      final dos = systems.singleWhere((s) => s.name == 'DOS');
      final games = await repo.getGames();
      expect(games.length, 2);
      expect(games.every((g) => g.systemId == dos.id), isTrue);
    });
  });
}
