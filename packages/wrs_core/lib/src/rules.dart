/// All numbers of the game in one place. Lengths are in map units.
abstract final class Rules {
  static const minPlayers = 2, maxPlayers = 4;

  // Map
  static const mapWidth = 1480, mapHeight = 540;
  static const minStarDistance = 120;

  /// How far a star sees, and how far neighbours are apart at most.
  static const sight = 250;
  static const placementAttempts = 100;

  // Production
  static const minRate = 1, maxRate = 8;
  static const maxNaturalRate = 5;
  static const homeRate = 3;

  /// Upgrading goes on by itself until this rate is reached.
  static const upgradeUntil = 3;
  static const conquestLoss = 1;

  // Ships at the start
  static const neutralShipsLow = 2, neutralShipsHigh = 5; // times the rate
  static const startShips = 30, minStartShips = 20, maxStartShips = 40;

  // Ships
  static const fighterSpeed = 150;

  // Battle
  static const defenderPercent = 150;
  static const hitPercent = 30;
}

enum GalaxySize {
  small(8, 3),
  medium(15, 5),
  large(22, 7);

  const GalaxySize(this._base, this._perPlayer);
  final int _base, _perPlayer;

  int stars(int players) => _base + players * _perPlayer;
}

/// How a game is won. Whoever is the only one left always wins.
enum Victory {
  conquest(null),
  dominance75(75),
  dominance60(60);

  const Victory(this.sharePercent);

  /// Share of the production of the whole map that is enough, or null.
  final int? sharePercent;
}

/// Rounds a fighter needs for a way, at least one. Without roots, so it is the
/// same on every platform.
int travelTime(int dx, int dy) {
  final squared = dx * dx + dy * dy;
  var rounds = 1;
  while (rounds * rounds * Rules.fighterSpeed * Rules.fighterSpeed < squared) {
    rounds++;
  }
  return rounds;
}
