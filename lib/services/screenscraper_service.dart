import 'dart:convert';

import 'package:http/http.dart' as http;

import 'storage_service.dart';

class ScreenscraperService {
  ScreenscraperService({http.Client? client, StorageService? storage})
      : _client = client ?? http.Client(),
        _storage = storage ?? StorageService();

  static const String _base = 'https://www.screenscraper.fr/api2';

  final http.Client _client;
  final StorageService _storage;

  final String devId = const String.fromEnvironment('SS_DEVID');
  final String devPassword = const String.fromEnvironment('SS_DEVPASSWORD');
  final String userId = const String.fromEnvironment('SS_USER');
  final String userPassword = const String.fromEnvironment('SS_PASSWORD');

  bool get isConfigured => devId.isNotEmpty && devPassword.isNotEmpty;

  Map<String, String> get _auth => {
        'devid': devId,
        'devpassword': devPassword,
        'softname': 'highscoreapp',
        if (userId.isNotEmpty) 'ssid': userId,
        if (userPassword.isNotEmpty) 'sspassword': userPassword,
        'output': 'json',
      };

  static String _normalizeUrl(String url) {
    if (url.startsWith('//')) return 'https:$url';
    if (url.startsWith('http://')) return url.replaceFirst('http://', 'https://');
    return url;
  }

  static String? _extractBoxUrl(dynamic node) {
    if (node is Map) {
      for (final entry in node.entries) {
        final key = entry.key.toString().toLowerCase();
        if (key.contains('box')) {
          final value = entry.value;
          if (value is List && value.isNotEmpty) {
            final first = value.first;
            if (first is Map && first['url'] != null) {
              return first['url'] as String;
            }
          }
          if (value is Map && value['url'] != null) {
            return value['url'] as String;
          }
        }
      }
      for (final value in node.values) {
        final found = _extractBoxUrl(value);
        if (found != null) return found;
      }
    } else if (node is List) {
      for (final item in node) {
        final found = _extractBoxUrl(item);
        if (found != null) return found;
      }
    }
    return null;
  }

  Future<String?> searchBoxArtUrl({
    required String systemId,
    required String query,
  }) async {
    if (!isConfigured) {
      throw StateError('ScreenScraper credentials are not configured');
    }
    final searchUri = Uri.parse('$_base/gameRecherche.php').replace(
      queryParameters: {
        ..._auth,
        'systemeid': systemId,
        'recherche': query,
      },
    );
    final searchRes = await _client.get(searchUri);
    if (searchRes.statusCode != 200) return null;
    final searchData = jsonDecode(searchRes.body);
    final jeux = searchData['response']?['jeux'];
    if (jeux is! List || jeux.isEmpty) return null;
    final gameId = jeux.first['id'];
    final infoUri = Uri.parse('$_base/gameinfos.php').replace(
      queryParameters: {
        ..._auth,
        'systemeid': systemId,
        'id': '$gameId',
      },
    );
    final infoRes = await _client.get(infoUri);
    if (infoRes.statusCode != 200) return null;
    final info = jsonDecode(infoRes.body);
    final images = info['response']?['jeu']?['images'];
    if (images == null) return null;
    final url = _extractBoxUrl(images);
    return url == null ? null : _normalizeUrl(url);
  }

  Future<String?> fetchAndCacheBoxArt({
    required String systemId,
    required String query,
  }) async {
    final url = await searchBoxArtUrl(systemId: systemId, query: query);
    if (url == null) return null;
    final res = await _client.get(Uri.parse(url));
    if (res.statusCode != 200) return null;
    return _storage.saveImageBytes(
      res.bodyBytes,
      subdir: 'boxart',
      filename: '${DateTime.now().millisecondsSinceEpoch}.png',
    );
  }
}
