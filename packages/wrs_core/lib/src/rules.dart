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

  /// Bombers come in batches as large as the rate, one in this many rounds.
  static const bomberRounds = 2;

  // Batteries
  static const maxBatteries = 5;

  /// What the first battery costs in ships; the second costs twice as much and
  /// so on. A star spends its rate on it each round.
  static const batteryCost = 3;

  /// Building batteries goes on by itself until there are this many.
  static const batteriesUntil = 2;

  /// Fighters one battery shoots down in every fleet, before the battle. Only
  /// half as many bombers.
  static const batteryKills = 5;

  // Ships at the start
  static const neutralShipsLow = 2, neutralShipsHigh = 5; // times the rate
  static const startShips = 30, minStartShips = 20, maxStartShips = 40;

  // Ships
  static const fighterSpeed = 150, bomberSpeed = 100;

  /// Shots per round of battle, in percent of a fighter.
  static const bomberAttack = 150, bomberDefense = 80;

  /// So many bombers destroy one battery before it shoots. That makes them
  /// cheaper than fighters against a fortress, and only there.
  static const bombersPerBattery = 2;

  /// Fewer bombers do not harm the production of a star.
  static const minRaiders = 4;
  static const maxRaidLoss = 3;

  /// Fighters get tired: how many rounds are free, what each further one
  /// costs and what is left at least, in percent of their attack.
  static const freshRounds = 2, tiredness = 20, minMorale = 50;

  // Uprisings
  /// The strength of a player: what a star, ten ships and a rate of ten count.
  static const strengthStar = 40, strengthShips = 10, strengthRate = 50;

  /// Stars rise against players above this strength, in percent of the average.
  static const calmStrength = 130;

  /// Chance per round for an average star, in thousandths for each percent more.
  static const unrest = 3;

  /// Times the rate.
  static const rebels = 3;

  /// Rounds without another one at the same star.
  static const calmRounds = 100;

  // Pacts
  /// Rounds in which an offer can be accepted, and in which a pact still
  /// holds after notice.
  static const offerRounds = 5, noticeRounds = 5;

  // Battle
  static const hitPercent = 30;
}

/// How many of the rules are used. The names are part of saved games.
enum RuleSet {
  /// Only fighters, which never get tired, no uprisings and no pacts.
  basic,
  standard;

  bool get isBasic => this == basic;

  /// Only a suggestion, as fog can be chosen with all rules.
  bool get suggestsFog => !isBasic;

  /// What is left of the attack of fighters after a journey, in percent.
  int moraleAfter(int rounds) {
    if (isBasic) return 100;
    final left = 100 - (rounds - Rules.freshRounds) * Rules.tiredness;
    return left.clamp(Rules.minMorale, 100);
  }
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

/// How much better defenders shoot than attackers.
enum Balance {
  aggressive(100),
  standard(150),
  defensive(200);

  const Balance(this.defense);

  /// In percent.
  final int defense;
}

/// How large a fleet looks on the radar. Larger ones are seen from further away.
enum BlipSize {
  small(1, 90),
  medium(10, 150),
  large(30, 210),
  huge(60, 250);

  const BlipSize(this.from, this.range);

  /// The smallest number of ships and the distance to a star.
  final int from, range;

  static BlipSize of(int ships) => values.lastWhere((s) => ships >= s.from);
}

/// Rounds needed for a way, at least one. Without roots, so it is the same on
/// every platform.
int travelTime(int dx, int dy, [int speed = Rules.fighterSpeed]) {
  final squared = dx * dx + dy * dy;
  var rounds = 1;
  while (rounds * rounds * speed * speed < squared) {
    rounds++;
  }
  return rounds;
}
