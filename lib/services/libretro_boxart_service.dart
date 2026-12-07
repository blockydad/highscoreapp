import 'dart:convert';

import 'package:http/http.dart' as http;

import 'storage_service.dart';

/// Box art from the libretro-thumbnails collection on GitHub, which needs no
/// account or API key. Used when ScreenScraper credentials aren't set.
///
/// Each system is a repo holding a `Named_Boxarts` folder of PNGs named
/// after No-Intro titles, such as `Pitfall! (USA).png`. The folder's file
/// list is fetched once per system per app run and matched to the typed name.
class LibretroBoxArtService {
  LibretroBoxArtService({http.Client? client, StorageService? storage})
      : _client = client ?? http.Client(),
        _storage = storage ?? StorageService();

  final http.Client _client;
  final StorageService _storage;
  final Map<String, List<String>> _listings = {};

  /// Our seed system keys to libretro-thumbnails repos.
  static const Map<String, String> repos = {
    'atari-2600': 'Atari_-_2600',
    'intellivision': 'Mattel_-_Intellivision',
    'odyssey2': 'Magnavox_-_Odyssey2',
    'vectrex': 'GCE_-_Vectrex',
    'colecovision': 'Coleco_-_ColecoVision',
    'channelf': 'Fairchild_-_Channel_F',
    'arcadia-2001': 'Emerson_-_Arcadia_2001',
    'atari-5200': 'Atari_-_5200',
    'atari-7800': 'Atari_-_7800',
    'nes': 'Nintendo_-_Nintendo_Entertainment_System',
    'atari-8bit': 'Atari_-_8-bit',
    'vic-20': 'Commodore_-_VIC-20',
    'c64': 'Commodore_-_64',
    'zx-spectrum': 'Sinclair_-_ZX_Spectrum',
    'nec-pc': 'NEC_-_PC-8001_-_PC-8801',
    'dos': 'DOS',
    'sg-1000': 'Sega_-_SG-1000',
    'master-system': 'Sega_-_Master_System_-_Mark_III',
    'amstrad': 'Amstrad_-_CPC',
    'msx': 'Microsoft_-_MSX',
    'amiga': 'Commodore_-_Amiga',
    'arcade': 'MAME',
    'game-boy': 'Nintendo_-_Game_Boy',
    'turbografx-16': 'NEC_-_PC_Engine_-_TurboGrafx_16',
    'atari-lynx': 'Atari_-_Lynx',
    'atari-st': 'Atari_-_ST',
  };

  static bool supports(String? systemKey) => repos.containsKey(systemKey);

  Future<List<String>> _listing(String repo) async {
    final cached = _listings[repo];
    if (cached != null) return cached;
    final root = await _getJson(
      'https://api.github.com/repos/libretro-thumbnails/$repo/git/trees/HEAD',
    );
    final folder = (root['tree'] as List).cast<Map>().firstWhere(
          (e) => e['path'] == 'Named_Boxarts',
          orElse: () => const {},
        );
    if (folder['sha'] == null) return _listings[repo] = const [];
    final tree = await _getJson(
      'https://api.github.com/repos/libretro-thumbnails/$repo/git/trees/${folder['sha']}',
    );
    return _listings[repo] = [
      for (final e in (tree['tree'] as List).cast<Map>())
        if ((e['path'] as String).toLowerCase().endsWith('.png'))
          e['path'] as String,
    ];
  }

  Future<Map<String, Object?>> _getJson(String url) async {
    final res = await _client.get(
      Uri.parse(url),
      headers: {'Accept': 'application/vnd.github+json'},
    );
    if (res.statusCode == 403 || res.statusCode == 429) {
      throw StateError('The box art library is busy. Try again in a while.');
    }
    if (res.statusCode != 200) {
      throw StateError('Box art lookup failed (${res.statusCode}).');
    }
    return (jsonDecode(res.body) as Map).cast<String, Object?>();
  }

  /// Fetches box art for [query] on the system with seed key [systemKey] and
  /// saves it to app storage. Returns the stored path, or null if no match.
  Future<String?> fetchAndCacheBoxArt({
    required String systemKey,
    required String query,
  }) async {
    final repo = repos[systemKey];
    if (repo == null) return null;
    final file = bestMatch(query, await _listing(repo));
    if (file == null) return null;
    final url =
        'https://raw.githubusercontent.com/libretro-thumbnails/$repo/master/Named_Boxarts/${Uri.encodeComponent(file)}';
    final res = await _client.get(Uri.parse(url));
    if (res.statusCode != 200) return null;
    return _storage.saveImageBytes(
      res.bodyBytes,
      subdir: 'boxart',
      filename: '${DateTime.now().millisecondsSinceEpoch}.png',
    );
  }

  /// The libretro file name that best matches [query], or null. Game Rooms
  /// shares only this name, so friends' phones fetch the same public art.
  Future<String?> matchFile({
    required String systemKey,
    required String query,
  }) async {
    final repo = repos[systemKey];
    if (repo == null) return null;
    return bestMatch(query, await _listing(repo));
  }

  /// Lowercase letters and digits only, with "(...)"/"[...]" tags removed
  /// and a trailing ", The" moved to the front.
  static String normalize(String name) {
    var s = name.replaceAll(RegExp(r'\.png$', caseSensitive: false), '');
    s = s.replaceAll(RegExp(r'\s*[\(\[][^\)\]]*[\)\]]'), '');
    final the = RegExp(r'^(.*), the(\s*-.*)?$', caseSensitive: false)
        .firstMatch(s.trim());
    if (the != null) s = 'the ${the.group(1)}${the.group(2) ?? ''}';
    s = s.toLowerCase().replaceAll('&', 'and');
    // "Street Fighter 2" and "Street Fighter II" are the same game.
    const roman = ['', 'i', 'ii', 'iii', 'iv', 'v', 'vi', 'vii', 'viii', 'ix'];
    s = s.replaceAllMapped(
      RegExp(r'(?<![a-z0-9.])([2-9])(?![a-z0-9.])'),
      (m) => roman[int.parse(m[1]!)],
    );
    return s.replaceAll(RegExp(r'[^a-z0-9]'), '');
  }

  /// Region preference among equally good matches.
  static int _regionRank(String file) {
    const order = ['(USA', '(World', '(USA, Europe', '(Europe', '(Japan'];
    for (var i = 0; i < order.length; i++) {
      if (file.contains(order[i])) return i;
    }
    return order.length;
  }

  /// The best file for [query]: an exact title match, else the shortest
  /// title that starts with the query (so "Pitfall" finds "Pitfall! -
  /// Pitfall Harry's Jungle Adventure"). Releases without tags such as
  /// (Proto), (Beta) or (Hack) win ties, then by region.
  static String? bestMatch(String query, List<String> files) {
    final q = normalize(query);
    if (q.isEmpty) return null;
    final exact = <String>[];
    final main = <String>[];
    final prefix = <String>[];
    for (final f in files) {
      final n = normalize(f);
      if (n == q) {
        exact.add(f);
      } else if (n.startsWith(q)) {
        // "Pitfall!" should find "Pitfall! - Pitfall Harry's Jungle
        // Adventure" before "Pitfall II - Lost Caverns".
        final base = f.split(RegExp(r' - |: ')).first;
        (normalize(base) == q ? main : prefix).add(f);
      }
    }
    int penalty(String f) => RegExp(
          r'\((Proto|Beta|Demo|Hack|Pirate|Unl|Sample)|\[(h|b|a|t|f|o)[\] \d]',
          caseSensitive: false,
        ).hasMatch(f)
            ? 1
            : 0;
    int compare(String a, String b) {
      final p = penalty(a).compareTo(penalty(b));
      if (p != 0) return p;
      final la = normalize(a).length.compareTo(normalize(b).length);
      if (la != 0) return la;
      final r = _regionRank(a).compareTo(_regionRank(b));
      if (r != 0) return r;
      return a.length.compareTo(b.length);
    }

    final pool = exact.isNotEmpty
        ? exact
        : main.isNotEmpty
            ? main
            : prefix;
    if (pool.isEmpty) return null;
    pool.sort(compare);
    return pool.first;
  }
}
