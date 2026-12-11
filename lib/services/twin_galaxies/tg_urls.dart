/// Links back to Twin Galaxies pages.
///
/// TEMPORARY: Twin Galaxies plans to return each track's own link as
/// `canonicalUrl`. Until then the address is put together here from the slugs
/// the API returned (never from names, since some slugs are spelled
/// differently). This is the only place that knows TG's URL layout, and the
/// built addresses are never saved, backed up or shared: they are worked out
/// each time they're shown. When `canonicalUrl` goes live, it is used as-is
/// and this builder can be deleted.
class TgUrls {
  TgUrls._();

  static const String site = 'https://www.twingalaxies.com';

  static String _seg(String s) => Uri.encodeComponent(s);

  /// Accepts TG's own link only if it points at Twin Galaxies over https.
  static String? _canonical(String? url) {
    if (url == null) return null;
    final u = Uri.tryParse(url);
    if (u == null || u.scheme != 'https') return null;
    final host = u.host.toLowerCase();
    if (host != 'twingalaxies.com' && !host.endsWith('.twingalaxies.com')) {
      return null;
    }
    return u.toString();
  }

  /// A track's leaderboard page (platform first).
  static String track({
    String? canonicalUrl,
    required String platformSlug,
    required String gameSlug,
    required String variationSlug,
  }) =>
      _canonical(canonicalUrl) ??
      '$site/records/leaderboard/game-performance/'
          '${_seg(platformSlug)}/${_seg(gameSlug)}/${_seg(variationSlug)}';

  /// A game's page on one platform, listing all its tracks (game first).
  static String game({
    String? canonicalUrl,
    required String gameSlug,
    required String platformSlug,
  }) =>
      _canonical(canonicalUrl) ??
      '$site/games/leaderboard-details/${_seg(gameSlug)}/${_seg(platformSlug)}';
}
