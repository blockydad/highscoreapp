import 'tg_sanitize.dart';
import 'tg_urls.dart';

export 'tg_urls.dart' show TgUrls;

/// The exact attribution Twin Galaxies asked for. Shown under any track
/// information, always with a link to that track's Twin Galaxies page.
const String tgAttribution =
    'Track information and rules provided by Twin Galaxies';

/// How scores on a linked game are labelled, everywhere they appear.
const String tgJournalNotice =
    'Personal journal entry. Not submitted to or verified by Twin Galaxies.';

/// One page of results, with Twin Galaxies' own paging fields.
class TgPage<T> {
  const TgPage({
    required this.items,
    required this.page,
    required this.total,
    required this.nextPage,
    required this.pageLimitReached,
    this.coverage,
  });

  final List<T> items;
  final int page;
  final int? total;
  final int? nextPage;

  /// True when more results exist than the API will page through.
  final bool pageLimitReached;

  /// TG's note on what the listing covers (shown as-is, sanitized).
  final String? coverage;

  static TgPage<T> parse<T>(
    Map<String, Object?> structured,
    T Function(Map<String, Object?>) item,
  ) {
    final data = (structured['data'] as Map?)?.cast<String, Object?>() ?? {};
    final items = (data['items'] as List? ?? const [])
        .whereType<Map>()
        .map((m) => item(m.cast<String, Object?>()))
        .toList();
    return TgPage(
      items: items,
      page: _int(data['page']) ?? 1,
      total: _int(data['total']),
      nextPage: _int(data['nextPage']),
      pageLimitReached: data['pageLimitReached'] == true,
      coverage: structured['coverage'] is String
          ? TgSanitize.toPlainText(structured['coverage'] as String)
          : null,
    );
  }
}

String? _site(Object? v) => v == 'main' || v == 'dev1' ? v as String : null;

int? _int(Object? v) =>
    v is int ? v : (v is num ? v.toInt() : int.tryParse('$v'));

/// A game on one platform, from tg_record_search_games_v1.
class TgGameMatch {
  const TgGameMatch({
    required this.gameId,
    required this.platformId,
    required this.gameSlug,
    required this.platformSlug,
    required this.gameName,
    required this.platformName,
  });

  final int gameId;
  final int platformId;
  final String gameSlug;
  final String platformSlug;
  final String gameName;
  final String platformName;

  static TgGameMatch? fromJson(Map<String, Object?> m) {
    final gameId = _int(m['gameId']);
    final platformId = _int(m['platformId']);
    final gameSlug = m['gameSlug'];
    final platformSlug = m['platformSlug'];
    if (gameId == null ||
        platformId == null ||
        gameSlug is! String ||
        platformSlug is! String) {
      return null;
    }
    return TgGameMatch(
      gameId: gameId,
      platformId: platformId,
      gameSlug: gameSlug,
      platformSlug: platformSlug,
      gameName: TgSanitize.toPlainText('${m['gameName'] ?? gameSlug}'),
      platformName: TgSanitize.toPlainText(
        '${m['platformName'] ?? platformSlug}',
      ),
    );
  }

  String get pageUrl =>
      TgUrls.game(gameSlug: gameSlug, platformSlug: platformSlug);
}

/// A track (TG calls it a variation) with its rules, from
/// tg_record_list_tracks_v1. Rules are kept as TG sent them and sanitized
/// only when shown.
class TgTrack {
  const TgTrack({
    required this.gameId,
    required this.platformId,
    required this.variationId,
    required this.gameSlug,
    required this.platformSlug,
    required this.variationSlug,
    required this.title,
    required this.acceptsNewScores,
    required this.direction,
    required this.rulesTrack,
    required this.rulesAdditional,
    required this.rulesPlatform,
    required this.incompleteFields,
    required this.missingRuleFields,
    this.observedAt,
    this.publicRulesRevision,
    this.catalogSite,
    this.canonicalUrl,
  });

  final int gameId;
  final int platformId;
  final int variationId;
  final String gameSlug;
  final String platformSlug;
  final String variationSlug;
  final String title;
  final bool? acceptsNewScores;

  /// "higher" or "lower" (which score wins), when given.
  final String? direction;
  final String rulesTrack;
  final String rulesAdditional;
  final String rulesPlatform;

  /// Fields TG flagged as truncated or unavailable (any list whose key
  /// mentions truncated or unavailable), as TG named them.
  final List<String> incompleteFields;

  /// Rules fields missing from the response entirely (not just empty).
  final List<String> missingRuleFields;
  final String? observedAt;

  /// TG's checksum of the rules as observed (64 hex). Sent to the evidence
  /// planner only as copied from the same observation the player read.
  final String? publicRulesRevision;

  /// Which TG catalogue the observation came from ("main" or "dev1").
  final String? catalogSite;

  /// TG's own link for the track, once their API sends one.
  final String? canonicalUrl;

  TgTrack withCatalogSite(String? site) => TgTrack(
    gameId: gameId,
    platformId: platformId,
    variationId: variationId,
    gameSlug: gameSlug,
    platformSlug: platformSlug,
    variationSlug: variationSlug,
    title: title,
    acceptsNewScores: acceptsNewScores,
    direction: direction,
    rulesTrack: rulesTrack,
    rulesAdditional: rulesAdditional,
    rulesPlatform: rulesPlatform,
    incompleteFields: incompleteFields,
    missingRuleFields: missingRuleFields,
    observedAt: observedAt,
    publicRulesRevision: publicRulesRevision,
    catalogSite: site ?? catalogSite,
    canonicalUrl: canonicalUrl,
  );

  bool get isComplete => incompleteFields.isEmpty && missingRuleFields.isEmpty;

  String get pageUrl => TgUrls.track(
    canonicalUrl: canonicalUrl,
    platformSlug: platformSlug,
    gameSlug: gameSlug,
    variationSlug: variationSlug,
  );

  static TgTrack? fromJson(Map<String, Object?> m) {
    final gameId = _int(m['gameId']);
    final platformId = _int(m['platformId']);
    final variationId = _int(m['variationId']);
    final gameSlug = m['gameSlug'];
    final platformSlug = m['platformSlug'];
    final variationSlug = m['variationSlug'];
    if (gameId == null ||
        platformId == null ||
        variationId == null ||
        gameSlug is! String ||
        platformSlug is! String ||
        variationSlug is! String) {
      return null;
    }
    final rulesRaw = m['rules'];
    final rules = rulesRaw is Map ? rulesRaw.cast<String, Object?>() : null;
    final missing = <String>[
      if (rules == null)
        'rules'
      else
        for (final k in ['track', 'additional', 'platform'])
          if (rules[k] is! String) 'rules.$k',
    ];
    final incomplete = <String>[];
    for (final e in m.entries) {
      final k = e.key.toLowerCase();
      if ((k.contains('truncat') || k.contains('unavailable')) &&
          e.value is List) {
        incomplete.addAll((e.value as List).map((v) => '$v'));
      }
    }
    return TgTrack(
      gameId: gameId,
      platformId: platformId,
      variationId: variationId,
      gameSlug: gameSlug,
      platformSlug: platformSlug,
      variationSlug: variationSlug,
      title: TgSanitize.toPlainText('${m['title'] ?? variationSlug}'),
      acceptsNewScores: m['acceptsNewScores'] is bool
          ? m['acceptsNewScores'] as bool
          : null,
      direction: m['direction'] is String ? m['direction'] as String : null,
      rulesTrack: (rules?['track'] as String?) ?? '',
      rulesAdditional: (rules?['additional'] as String?) ?? '',
      rulesPlatform: (rules?['platform'] as String?) ?? '',
      incompleteFields: incomplete,
      missingRuleFields: missing,
      observedAt: m['observedAt'] as String?,
      publicRulesRevision: _revision(m['publicRulesRevision']),
      catalogSite: _site(m['catalogSite']),
      canonicalUrl: m['canonicalUrl'] is String
          ? m['canonicalUrl'] as String
          : null,
    );
  }

  static String? _revision(Object? v) =>
      v is String && RegExp(r'^[a-f0-9]{64}$').hasMatch(v) ? v : null;

  Map<String, Object?> toJson() => {
    'gameId': gameId,
    'platformId': platformId,
    'variationId': variationId,
    'gameSlug': gameSlug,
    'platformSlug': platformSlug,
    'variationSlug': variationSlug,
    'title': title,
    'acceptsNewScores': acceptsNewScores,
    'direction': direction,
    'rules': {
      if (!missingRuleFields.contains('rules.track') &&
          !missingRuleFields.contains('rules'))
        'track': rulesTrack,
      if (!missingRuleFields.contains('rules.additional') &&
          !missingRuleFields.contains('rules'))
        'additional': rulesAdditional,
      if (!missingRuleFields.contains('rules.platform') &&
          !missingRuleFields.contains('rules'))
        'platform': rulesPlatform,
    },
    'truncatedFields': incompleteFields,
    'observedAt': observedAt,
  };
}

/// The track a player linked to one of their games. Only IDs, slugs (needed
/// for the link back to Twin Galaxies) and the names to show are stored.
class TgLink {
  const TgLink({
    required this.gameId,
    required this.tgGameId,
    required this.tgPlatformId,
    required this.tgVariationId,
    required this.gameSlug,
    required this.platformSlug,
    required this.variationSlug,
    required this.trackTitle,
    required this.platformName,
    required this.linkedAt,
  });

  /// This app's game id.
  final int gameId;
  final int tgGameId;
  final int tgPlatformId;
  final int tgVariationId;
  final String gameSlug;
  final String platformSlug;
  final String variationSlug;
  final String trackTitle;
  final String platformName;
  final String linkedAt;

  String get pageUrl => TgUrls.track(
    platformSlug: platformSlug,
    gameSlug: gameSlug,
    variationSlug: variationSlug,
  );

  factory TgLink.fromMap(Map<String, Object?> m) => TgLink(
    gameId: m['game_id'] as int,
    tgGameId: m['tg_game_id'] as int,
    tgPlatformId: m['tg_platform_id'] as int,
    tgVariationId: m['tg_variation_id'] as int,
    gameSlug: m['game_slug'] as String,
    platformSlug: m['platform_slug'] as String,
    variationSlug: m['variation_slug'] as String,
    trackTitle: m['track_title'] as String,
    platformName: (m['platform_name'] as String?) ?? '',
    linkedAt: m['linked_at'] as String,
  );

  Map<String, Object?> toMap() => {
    'game_id': gameId,
    'tg_game_id': tgGameId,
    'tg_platform_id': tgPlatformId,
    'tg_variation_id': tgVariationId,
    'game_slug': gameSlug,
    'platform_slug': platformSlug,
    'variation_slug': variationSlug,
    'track_title': trackTitle,
    'platform_name': platformName,
    'linked_at': linkedAt,
  };
}
