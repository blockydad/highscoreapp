import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import '../repository.dart';
import 'backup_service.dart';
import 'google_sign_in_gate.dart';
import 'prefs.dart';

/// Gets a Google access token for [scope]. With [interactive] false it must
/// not show any UI and returns null when the user would have to choose.
typedef TokenProvider = Future<String?> Function(
  String scope, {
  required bool interactive,
});

/// Premium automatic backup to the user's own Google Drive, in the app's
/// hidden app-data folder (it doesn't show up in their Drive file list and
/// counts against their own storage). No server of ours is involved.
///
/// The backup is the same .zip as Settings > Export backup (data plus box
/// art, screenshots and custom logos). One copy is kept and replaced on
/// each backup. It runs when the app goes to the background and the data has
/// changed since the last backup.
class CloudBackupService extends ChangeNotifier {
  CloudBackupService({
    required this.repo,
    Prefs? prefs,
    http.Client? client,
    TokenProvider? tokens,
  })  : prefs = prefs ?? DevicePrefs(),
        _client = client ?? http.Client(),
        _tokens = tokens ?? googleTokens;

  final AppRepository repo;
  final Prefs prefs;
  final http.Client _client;
  final TokenProvider _tokens;

  static const String scope = 'https://www.googleapis.com/auth/drive.appdata';
  static const String fileName = 'attract-mode-backup.zip';
  static const String _api = 'https://www.googleapis.com/drive/v3/files';
  static const String _upload =
      'https://www.googleapis.com/upload/drive/v3/files';

  static const _kEnabled = 'cloud_backup_enabled';
  static const _kHash = 'cloud_backup_hash';
  static const _kLastAt = 'cloud_backup_last_at';

  bool _enabled = false;
  DateTime? _lastBackupAt;
  bool busy = false;
  String? lastError;

  bool get enabled => _enabled;
  DateTime? get lastBackupAt => _lastBackupAt;

  Future<void> load() async {
    _enabled = await prefs.getBool(_kEnabled);
    final at = await prefs.getString(_kLastAt);
    _lastBackupAt = at == null ? null : DateTime.tryParse(at);
    notifyListeners();
  }

  /// Turns automatic backup on (asking the user to pick a Google account
  /// the first time) and backs up straight away.
  Future<bool> enable() async {
    lastError = null;
    try {
      final token = await _tokens(scope, interactive: true);
      if (token == null) return false;
      _enabled = true;
      await prefs.setBool(_kEnabled, true);
      notifyListeners();
      return await backupNow(interactive: true);
    } catch (e) {
      lastError = _friendly(e);
      notifyListeners();
      return false;
    }
  }

  Future<void> disable() async {
    _enabled = false;
    await prefs.setBool(_kEnabled, false);
    notifyListeners();
  }

  /// A fingerprint of everything a backup holds, to skip unchanged backups.
  Future<String> fingerprint() async {
    final data = await repo.exportBackup()..remove('exported_at');
    final media = (await repo.mediaPaths()).toList()..sort();
    return sha1
        .convert(utf8.encode(jsonEncode({'d': data, 'm': media})))
        .toString();
  }

  /// Backs up if automatic backup is on, [premium] is active and anything
  /// changed since the last backup. Never shows UI; failures are kept in
  /// [lastError] and retried next time.
  Future<void> autoBackupIfNeeded({required bool premium}) async {
    if (!premium || !_enabled || busy) return;
    try {
      final hash = await fingerprint();
      if (hash == await prefs.getString(_kHash)) return;
      await backupNow(interactive: false, knownHash: hash);
    } catch (e) {
      lastError = _friendly(e);
    }
  }

  Future<bool> backupNow({bool interactive = true, String? knownHash}) async {
    if (busy) return false;
    busy = true;
    lastError = null;
    notifyListeners();
    try {
      final hash = knownHash ?? await fingerprint();
      final bytes = await BackupService(repo).buildZip();
      await _withToken(interactive, (token) async {
        final existing = await _find(token);
        if (existing == null) {
          await _create(token, bytes);
        } else {
          await _replace(token, existing['id'] as String, bytes);
        }
      });
      _lastBackupAt = DateTime.now();
      await prefs.setString(_kHash, hash);
      await prefs.setString(_kLastAt, _lastBackupAt!.toIso8601String());
      return true;
    } catch (e) {
      lastError = _friendly(e);
      return false;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// When the backup in Drive was made, or null if there is none.
  Future<DateTime?> cloudBackupTime() async {
    return _withToken(true, (token) async {
      final f = await _find(token);
      final t = f?['modifiedTime'] as String?;
      return t == null ? null : DateTime.tryParse(t)?.toLocal();
    });
  }

  /// Replaces all data with the backup from Drive. Returns the number of
  /// images restored, or null if there is no backup.
  Future<int?> restore() async {
    busy = true;
    lastError = null;
    notifyListeners();
    try {
      return await _withToken(true, (token) async {
        final f = await _find(token);
        if (f == null) return null;
        final res = await _client.get(
          Uri.parse('$_api/${f['id']}?alt=media'),
          headers: _auth(token),
        );
        _check(res);
        final images = await BackupService(repo).importBytes(res.bodyBytes);
        // What's on the phone now matches the cloud copy.
        await prefs.setString(_kHash, await fingerprint());
        return images;
      });
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<T> _withToken<T>(
    bool interactive,
    Future<T> Function(String token) body,
  ) async {
    final token = await _tokens(scope, interactive: interactive);
    if (token == null) {
      throw StateError('Google account not connected');
    }
    return body(token);
  }

  Map<String, String> _auth(String token) => {
        'Authorization': 'Bearer $token',
      };

  void _check(http.Response res) {
    if (res.statusCode >= 200 && res.statusCode < 300) return;
    throw StateError('Google Drive error ${res.statusCode}: ${res.body}');
  }

  Future<Map<String, Object?>?> _find(String token) async {
    final uri = Uri.parse(_api).replace(
      queryParameters: {
        'spaces': 'appDataFolder',
        'q': "name = '$fileName' and trashed = false",
        'fields': 'files(id,modifiedTime,size)',
        'orderBy': 'modifiedTime desc',
      },
    );
    final res = await _client.get(uri, headers: _auth(token));
    _check(res);
    final files = (jsonDecode(res.body)['files'] as List).cast<Map>();
    return files.isEmpty ? null : files.first.cast<String, Object?>();
  }

  Future<void> _create(String token, List<int> bytes) async {
    const boundary = 'attract-mode-backup-boundary';
    final meta = jsonEncode({
      'name': fileName,
      'parents': ['appDataFolder'],
    });
    final body = <int>[
      ...utf8.encode(
        '--$boundary\r\n'
        'Content-Type: application/json; charset=UTF-8\r\n\r\n'
        '$meta\r\n'
        '--$boundary\r\n'
        'Content-Type: application/zip\r\n\r\n',
      ),
      ...bytes,
      ...utf8.encode('\r\n--$boundary--'),
    ];
    final res = await _client.post(
      Uri.parse('$_upload?uploadType=multipart'),
      headers: {
        ..._auth(token),
        'Content-Type': 'multipart/related; boundary=$boundary',
      },
      body: body,
    );
    _check(res);
  }

  Future<void> _replace(String token, String id, List<int> bytes) async {
    final res = await _client.patch(
      Uri.parse('$_upload/$id?uploadType=media'),
      headers: {..._auth(token), 'Content-Type': 'application/zip'},
      body: bytes,
    );
    _check(res);
  }

  static String _friendly(Object e) {
    final s = e.toString();
    if (e is GoogleSignInException &&
        e.code == GoogleSignInExceptionCode.canceled) {
      // Android also reports setup problems as "canceled": keep Google's reason.
      final why = e.description;
      return why == null || why.isEmpty
          ? 'Google sign-in was cancelled (Google gave no reason).'
          : 'Google sign-in was cancelled ($why).';
    }
    if (s.contains('canceled') || s.contains('cancelled')) {
      return 'Google sign-in was cancelled.';
    }
    if (s.contains('not connected')) return 'Google account not connected.';
    return s.replaceFirst('Bad state: ', '');
  }

  /// Real tokens from Google Sign-In (Android: the app's OAuth client is
  /// matched by package name and signing certificate, so nothing secret is
  /// built into the app).
  static Future<String?> googleTokens(
    String scope, {
    required bool interactive,
  }) async {
    final g = await GoogleSignInGate.ready();
    final client = g.authorizationClient;
    final silent = await client.authorizationForScopes([scope]);
    if (silent != null) return silent.accessToken;
    if (!interactive) return null;
    return (await client.authorizeScopes([scope])).accessToken;
  }
}
