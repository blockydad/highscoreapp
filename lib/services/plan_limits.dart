/// The free plan's limits: one system and up to 30 games. The first system
/// a free user adds a game to becomes their system. Users already over the
/// limit (from before it existed, or after premium lapses) keep everything
/// but can't add more until they upgrade.
class FreePlan {
  static const int maxGames = 30;
  static const int maxSystems = 1;
}

/// Why the free plan blocks an action.
enum LimitBlock { none, gameLimit, systemLimit }

class PlanLimits {
  PlanLimits._();

  /// [gamesPerSystem] maps system id to its number of games.
  static LimitBlock checkAddGame({
    required bool premium,
    required Map<int, int> gamesPerSystem,
    required int systemId,
  }) {
    if (premium) return LimitBlock.none;
    final total = gamesPerSystem.values.fold(0, (a, b) => a + b);
    final used = {
      for (final e in gamesPerSystem.entries)
        if (e.value > 0) e.key,
    };
    if (used.length > FreePlan.maxSystems ||
        (used.isNotEmpty && !used.contains(systemId))) {
      return LimitBlock.systemLimit;
    }
    if (total >= FreePlan.maxGames) return LimitBlock.gameLimit;
    return LimitBlock.none;
  }

  /// Moving a game from [fromSystemId] to [toSystemId] (Configure). Allowed
  /// when the free user still ends up on a single system.
  static LimitBlock checkMoveGame({
    required bool premium,
    required Map<int, int> gamesPerSystem,
    required int fromSystemId,
    required int toSystemId,
  }) {
    if (premium || fromSystemId == toSystemId) return LimitBlock.none;
    final after = Map<int, int>.from(gamesPerSystem);
    after[fromSystemId] = (after[fromSystemId] ?? 1) - 1;
    after[toSystemId] = (after[toSystemId] ?? 0) + 1;
    final used = after.entries.where((e) => e.value > 0).length;
    return used > FreePlan.maxSystems
        ? LimitBlock.systemLimit
        : LimitBlock.none;
  }

  /// The free user's system: the one their games are on, if just one.
  static int? homeSystem(Map<int, int> gamesPerSystem) {
    final used = [
      for (final e in gamesPerSystem.entries)
        if (e.value > 0) e.key,
    ];
    return used.length == 1 ? used.first : null;
  }
}
