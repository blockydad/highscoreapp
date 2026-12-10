import 'dart:convert';

import '../../repository.dart';
import 'tg_client.dart';
import 'tg_evidence.dart';
import 'tg_models.dart';

/// A result plus when Twin Galaxies sent it (cached results are reused for
/// up to [TwinGalaxiesService.cacheFor]).
class TgFetched<T> {
  const TgFetched(this.value, this.fetchedAt, {required this.fromCache});
  final T value;
  final DateTime fetchedAt;
  final bool fromCache;
}

/// Premium Twin Galaxies track link. Every call here starts from a tap: the
/// app never fetches in the background, never prefetches, and never walks
/// TG's catalogue. Responses are cached on the phone for a day so repeat
/// views don't hit TG again; only the linked track's IDs and slugs are kept
/// longer than that.
class TwinGalaxiesService {
  TwinGalaxiesService({
    required this.repo,
    TgClient? client,
    DateTime Function()? clock,
  }) : client = client ?? TgClient(),
       _now = clock ?? DateTime.now;

  static const Duration cacheFor = Duration(hours: 24);

  /// TG pages hold 5 items and stop at page 20.
  static const int maxPages = 20;

  final AppRepository repo;
  final TgClient client;
  final DateTime Function() _now;

  /// TG platform ids for systems where we know them, so a search can be
  /// narrowed to the game's platform. Others search every platform.
  static const Map<String, int> knownPlatforms = {
    'arcade': 2,
    'atari-2600': 5,
    'atari-8bit': 6,
    'atari-5200': 7,
    'atari-7800': 8,
    'c64': 14,
  };

  Future<TgFetched<Map<String, Object?>>> _cached(
    String key,
    String tool,
    Map<String, Object?> args, {
    bool refresh = false,
  }) async {
    final now = _now();
    if (!refresh) {
      final hit = await repo.tgCacheGet(key, cacheFor, now);
      if (hit != null) {
        final decoded = jsonDecode(hit) as Map<String, Object?>;
        final at = DateTime.fromMillisecondsSinceEpoch(
          (decoded['_fetchedAt'] as int?) ?? now.millisecondsSinceEpoch,
        );
        return TgFetched(
          (decoded['body'] as Map).cast<String, Object?>(),
          at,
          fromCache: true,
        );
      }
    }
    final body = await client.callTool(tool, args);
    await repo.tgCachePrune(cacheFor, now);
    await repo.tgCachePut(
      key,
      jsonEncode({'_fetchedAt': now.millisecondsSinceEpoch, 'body': body}),
      now,
    );
    return TgFetched(body, now, fromCache: false);
  }

  /// One page of games matching [query], optionally on one TG platform.
  Future<TgPage<TgGameMatch>> searchGames(
    String query, {
    int? platformId,
    int page = 1,
  }) async {
    final q = query.trim();
    if (q.length < 2) {
      throw const TgException('Type at least 2 letters to search.');
    }
    final trimmed = q.length > 80 ? q.substring(0, 80) : q;
    final args = <String, Object?>{
      'query': trimmed,
      'platformId': ?platformId,
      if (page > 1) 'page': page,
    };
    final res = await _cached(
      'search|${trimmed.toLowerCase()}|${platformId ?? ''}|$page',
      'tg_record_search_games_v1',
      args,
    );
    final parsed = TgPage.parse(res.value, TgGameMatch.fromJson);
    return TgPage(
      items: parsed.items.whereType<TgGameMatch>().toList(),
      page: parsed.page,
      total: parsed.total,
      nextPage: parsed.nextPage,
      pageLimitReached: parsed.pageLimitReached,
      coverage: parsed.coverage,
    );
  }

  /// One page of tracks for a game on a platform.
  Future<TgFetched<TgPage<TgTrack>>> listTracks({
    required int gameId,
    required int platformId,
    required String gameSlug,
    required String platformSlug,
    int page = 1,
    bool refresh = false,
  }) async {
    final res = await _cached(
      'tracks|$gameId|$platformId|$page',
      'tg_record_list_tracks_v1',
      {
        'gameId': gameId,
        'platformId': platformId,
        'gameSlug': gameSlug,
        'platformSlug': platformSlug,
        if (page > 1) 'page': page,
      },
      refresh: refresh,
    );
    final parsed = TgPage.parse(res.value, TgTrack.fromJson);
    final site = res.value['catalogSite'];
    return TgFetched(
      TgPage(
        items: parsed.items
            .whereType<TgTrack>()
            .map((t) => t.withCatalogSite(site is String ? site : null))
            .toList(),
        page: parsed.page,
        total: parsed.total,
        nextPage: parsed.nextPage,
        pageLimitReached: parsed.pageLimitReached,
        coverage: parsed.coverage,
      ),
      res.fetchedAt,
      fromCache: res.fromCache,
    );
  }

  /// The current public rules for a linked track: pages through the game's
  /// tracks (following TG's nextPage) until it finds the linked one. Null if
  /// TG no longer lists it.
  Future<TgFetched<TgTrack>?> rulesFor(
    TgLink link, {
    bool refresh = false,
  }) async {
    int? page = 1;
    var seen = 0;
    while (page != null && seen < maxPages) {
      seen++;
      final res = await listTracks(
        gameId: link.tgGameId,
        platformId: link.tgPlatformId,
        gameSlug: link.gameSlug,
        platformSlug: link.platformSlug,
        page: page,
        refresh: refresh,
      );
      for (final t in res.value.items) {
        if (t.variationId == link.tgVariationId) {
          return TgFetched(t, res.fetchedAt, fromCache: res.fromCache);
        }
      }
      final next = res.value.nextPage;
      page = (next != null && next > page) ? next : null;
    }
    return null;
  }

  Future<void> link(int gameId, TgGameMatch game, TgTrack track) =>
      repo.setTgLink(
        TgLink(
          gameId: gameId,
          tgGameId: track.gameId,
          tgPlatformId: track.platformId,
          tgVariationId: track.variationId,
          gameSlug: track.gameSlug,
          platformSlug: track.platformSlug,
          variationSlug: track.variationSlug,
          trackTitle: track.title,
          platformName: game.platformName,
          linkedAt: _now().toIso8601String(),
        ),
      );

  Future<void> unlink(int gameId) => repo.clearTgLink(gameId);

  /// Planning guidance from TG for one observed track and the player's
  /// fixed-choice answers. Sent only when the player taps, never cached.
  Future<Map<String, Object?>> planEvidence(
    TgTrack track,
    Map<String, String> answers,
  ) => client.callTool(
    'tg_plan_recording_evidence',
    evidenceRequest(track, answers),
  );
}
