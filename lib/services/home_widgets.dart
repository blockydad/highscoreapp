import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;

import '../models.dart';
import '../repository.dart';
import 'media_paths.dart';

/// Bridge to the Android home-screen widgets (Quick Log and the High Score
/// Marquee). The app writes a small JSON feed of personal bests that the
/// native widgets read and draw; tapping a Quick Log widget opens the app
/// straight to the Add game sheet.
class HomeWidgets {
  HomeWidgets._();

  static const MethodChannel channel = MethodChannel('attractmode/widgets');

  /// The marquee shows at most this many games (each page is a bitmap, and
  /// launchers cap the memory a widget may use).
  static const int maxGames = 10;

  /// Bumped whenever a Quick Log widget asks for the Add game sheet while the
  /// app is already running.
  static final ValueNotifier<int> addGameRequests = ValueNotifier(0);

  static bool _listening = false;

  /// Starts listening for widget taps from the native side.
  static void listen() {
    if (_listening) return;
    _listening = true;
    channel.setMethodCallHandler((call) async {
      if (call.method == 'openAddGame') addGameRequests.value++;
      return null;
    });
  }

  /// True once if the app was launched by a Quick Log tap.
  static Future<bool> takeLaunchedForAddGame() async {
    try {
      return await channel.invokeMethod<bool>('takeLaunchAction') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// The key the marquee uses for [s]: its stable seed key, or its id for a
  /// system the user created.
  static String systemKey(RetroSystem s) => s.seedKey ?? 'id:${s.id}';

  /// Every game with at least one score, best score and its date, newest
  /// personal best first.
  static Future<Map<String, Object?>> buildFeed(AppRepository repo) async {
    final systems = {for (final s in await repo.getSystems()) s.id: s};
    final games = {for (final g in await repo.getGames()) g.id: g};
    final best = <int, ScoreEntry>{};
    for (final s in await repo.getAllScores()) {
      final b = best[s.gameId];
      if (b == null ||
          s.score > b.score ||
          (s.score == b.score && s.achievedOn.compareTo(b.achievedOn) > 0)) {
        best[s.gameId] = s;
      }
    }
    final entries = <Map<String, Object?>>[];
    final numbers = NumberFormat('#,##0');
    for (final e in best.entries) {
      final game = games[e.key];
      final system = game == null ? null : systems[game.systemId];
      if (game == null || system == null) continue;
      entries.add({
        'system': systemKey(system),
        'systemName': system.name.toUpperCase(),
        'name': game.name,
        'score': numbers.format(e.value.score),
        'date': _date(e.value.achievedOn),
        'sort': e.value.achievedOn,
        'art': MediaPaths.existingFile(game.boxArtPath)?.path,
      });
    }
    entries.sort((a, b) => (b['sort'] as String).compareTo(a['sort'] as String));
    return {'version': 1, 'games': entries};
  }

  static String _date(String iso) {
    final d = DateTime.tryParse(iso);
    return d == null ? '' : DateFormat('MMM d, y').format(d).toUpperCase();
  }

  /// Writes the feed for the widgets and asks them to redraw. Safe to call
  /// anywhere: it does nothing where there are no widgets (tests, iOS).
  static Future<void> publish(AppRepository repo) async {
    try {
      final feed = await buildFeed(repo);
      final file = File(p.join(MediaPaths.base, 'widgets', 'feed.json'));
      await file.parent.create(recursive: true);
      await file.writeAsString(jsonEncode(feed));
      if (Platform.isAndroid) await channel.invokeMethod<void>('refresh');
    } catch (_) {
      // Widgets are a nicety; never let them break the app.
    }
  }
}
