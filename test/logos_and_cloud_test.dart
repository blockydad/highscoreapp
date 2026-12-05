import 'dart:convert';
import 'dart:typed_data';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highscoreapp/db.dart';
import 'package:highscoreapp/repository.dart';
import 'package:highscoreapp/services/backup_service.dart';
import 'package:highscoreapp/services/cloud_backup_service.dart';
import 'package:highscoreapp/services/logo_pack_service.dart';
import 'package:highscoreapp/services/media_paths.dart';
import 'package:highscoreapp/services/prefs.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  late Directory tmp;

  Future<AppRepository> freshPhone(String name) async {
    final dir = Directory(p.join(tmp.path, name))..createSync();
    MediaPaths.setBaseForTesting(dir.path);
    final db = await openAppDatabaseAt(
      p.join(dir.path, 'highscore.db'),
      factory: databaseFactoryFfi,
    );
    return AppRepository(db);
  }

  Future<int> systemId(AppRepository repo, String key) async =>
      (await repo.getSystems()).singleWhere((s) => s.seedKey == key).id;

  List<int> pngBytes(int tag) => [0x89, 0x50, 0x4E, 0x47, tag];

  List<int> pack(Map<String, List<int>> logos) {
    final archive = Archive()
      ..addFile(
        ArchiveFile.bytes(
          'pack.json',
          utf8.encode(
            jsonEncode({
              'format': 'attract-mode-logo-pack',
              'version': 1,
              'systems': [
                for (final k in logos.keys) {'key': k, 'logo': 'logos/$k.png'},
                {'key': 'not-a-system', 'logo': 'logos/x.png'},
              ],
            }),
          ),
        ),
      );
    logos.forEach(
      (k, v) => archive.addFile(ArchiveFile.bytes('logos/$k.png', v)),
    );
    return ZipEncoder().encodeBytes(archive);
  }

  setUp(() => tmp = Directory.systemTemp.createTempSync('logos'));
  tearDown(() => MediaPaths.setBaseForTesting(null));

  test('a logo pack sets logos on every matching system at once', () async {
    final repo = await freshPhone('a');
    final n = await LogoPackService(repo).importBytes(
      Uint8List.fromList(
        pack({'atari-2600': pngBytes(1), 'c64': pngBytes(2)}),
      ),
    );
    expect(n, 2);
    expect(LogoPackService.isLogoPack(pack({'c64': pngBytes(2)})), isTrue);
    expect(
      LogoPackService.isLogoPack(await BackupService(repo).buildZip()),
      isFalse,
    );
    final atari = await repo.getSystem(await systemId(repo, 'atari-2600'));
    expect(MediaPaths.existingFile(atari!.customLogoPath)!.readAsBytesSync(),
        pngBytes(1));
    final nes = await repo.getSystem(await systemId(repo, 'nes'));
    expect(nes!.customLogoPath, isNull);
  });

  test('custom logos survive a backup and restore on a new phone', () async {
    final repo = await freshPhone('old');
    final atari = await systemId(repo, 'atari-2600');
    await repo.addGame(systemId: atari, name: 'Adventure');
    await LogoPackService(repo).importBytes(
      Uint8List.fromList(pack({'atari-2600': pngBytes(7)})),
    );
    final zip = await BackupService(repo).buildZip();
    expect(
      ZipDecoder().decodeBytes(zip).files.where((f) => f.name.startsWith('logos/')),
      hasLength(1),
    );

    final phone = await freshPhone('new');
    await BackupService(phone).importBytes(zip);
    final restored = await phone.getSystem(await systemId(phone, 'atari-2600'));
    expect(
      MediaPaths.existingFile(restored!.customLogoPath)!.readAsBytesSync(),
      pngBytes(7),
    );
    expect((await phone.getGames()).single.name, 'Adventure');
  });

  test('a backup from before custom logos restores, then a pack adds them',
      () async {
    final repo = await freshPhone('before');
    await repo.addGame(systemId: await systemId(repo, 'c64'), name: 'Impossible Mission');
    final data = await repo.exportBackup();
    // As written by the current release, which has no custom logos.
    data['systems'] = [
      for (final s in (data['systems'] as List).cast<Map<String, Object?>>())
        Map<String, Object?>.from(s)..remove('custom_logo_path'),
    ];
    final legacy = utf8.encode(jsonEncode(data));

    final phone = await freshPhone('after');
    await BackupService(phone).importBytes(legacy);
    await LogoPackService(phone).importBytes(
      Uint8List.fromList(pack({'c64': pngBytes(3)})),
    );
    final c64 = await phone.getSystem(await systemId(phone, 'c64'));
    expect(MediaPaths.existingFile(c64!.customLogoPath), isNotNull);
    expect((await phone.getGames()).single.name, 'Impossible Mission');
  });

  test('Drive backup uploads once, skips when unchanged, and restores',
      () async {
    final repo = await freshPhone('cloud');
    await repo.addGame(systemId: await systemId(repo, 'nes'), name: 'Contra');
    List<int>? stored;
    var uploads = 0;
    final client = MockClient((req) async {
      expect(req.headers['Authorization'], 'Bearer t0k');
      if (req.method == 'GET' && req.url.path.endsWith('/files')) {
        expect(req.url.queryParameters['spaces'], 'appDataFolder');
        return http.Response(
          jsonEncode({
            'files': [
              if (stored != null)
                {'id': 'f1', 'modifiedTime': '2026-12-05T10:00:00Z'},
            ],
          }),
          200,
        );
      }
      if (req.method == 'POST') {
        uploads++;
        expect(req.headers['content-type'], startsWith('multipart/related'));
        final body = req.bodyBytes;
        final start = utf8.encode('Content-Type: application/zip\r\n\r\n');
        final i = _indexOf(body, start) + start.length;
        stored = body.sublist(i, body.length - '\r\n--attract-mode-backup-boundary--'.length);
        return http.Response('{"id":"f1"}', 200);
      }
      if (req.method == 'PATCH') {
        uploads++;
        stored = req.bodyBytes;
        return http.Response('{"id":"f1"}', 200);
      }
      if (req.method == 'GET' && req.url.path.endsWith('/f1')) {
        return http.Response.bytes(stored!, 200);
      }
      return http.Response('unexpected ${req.method} ${req.url}', 400);
    });
    final prefs = MemoryPrefs();
    final cloud = CloudBackupService(
      repo: repo,
      prefs: prefs,
      client: client,
      tokens: (scope, {required interactive}) async => 't0k',
    );
    expect(await cloud.enable(), isTrue);
    expect(uploads, 1);
    await cloud.autoBackupIfNeeded(premium: true);
    expect(uploads, 1, reason: 'nothing changed');
    await repo.addGame(systemId: await systemId(repo, 'nes'), name: 'Gradius');
    await cloud.autoBackupIfNeeded(premium: false);
    expect(uploads, 1, reason: 'not premium');
    await cloud.autoBackupIfNeeded(premium: true);
    expect(uploads, 2);

    final phone = await freshPhone('cloud2');
    final restoreCloud = CloudBackupService(
      repo: phone,
      prefs: MemoryPrefs(),
      client: client,
      tokens: (scope, {required interactive}) async => 't0k',
    );
    await restoreCloud.restore();
    expect(
      (await phone.getGames()).map((g) => g.name).toSet(),
      {'Contra', 'Gradius'},
    );
  });
}

int _indexOf(List<int> hay, List<int> needle) {
  for (var i = 0; i <= hay.length - needle.length; i++) {
    var ok = true;
    for (var j = 0; j < needle.length && ok; j++) {
      ok = hay[i + j] == needle[j];
    }
    if (ok) return i;
  }
  return -1;
}
