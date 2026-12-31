import 'state.dart';

/// What a player is told about the last round.
sealed class GameEvent {
  const GameEvent();

  factory GameEvent.fromJson(Map<String, dynamic> j) => switch (j['type']) {
    'battle' => Battle(j['star'] as int, [
      for (final s in j['stages'] as List)
        Stage.fromJson(s as Map<String, dynamic>),
    ], rateLost: j['rateLost'] as int),
    'upgraded' => Upgraded(j['star'] as int, j['rate'] as int),
    'fortified' => Fortified(j['star'] as int, j['batteries'] as int),
    'uprising' => Uprising(
      j['star'] as int,
      rebels: Force.fromJson(j['rebels'] as Map<String, dynamic>),
      garrison: Force.fromJson(j['garrison'] as Map<String, dynamic>),
      left: Force.fromJson(j['left'] as Map<String, dynamic>),
      free: j['free'] as bool,
    ),
    'out' => PlayerOut(j['player'] as int),
    final type => throw FormatException('Unknown event $type'),
  };

  Map<String, dynamic> toJson();
}

/// Everything that happened at one star, one attacker after another.
class Battle extends GameEvent {
  const Battle(this.star, this.stages, {this.rateLost = 0});

  final int star;

  /// Never empty.
  final List<Stage> stages;

  /// How much less the star produces now.
  final int rateLost;

  /// Who holds the star now.
  int? get holder => stages.last.winner;

  @override
  Map<String, dynamic> toJson() => {
    'type': 'battle',
    'star': star,
    'stages': [for (final s in stages) s.toJson()],
    'rateLost': rateLost,
  };
}

/// One attacker against whoever holds the star at that moment.
class Stage {
  const Stage({
    required this.attacker,
    required this.defender,
    required this.attackers,
    required this.defenders,
    required this.attackersLeft,
    required this.defendersLeft,
    this.shotDown = Force.none,
    this.batteriesLost = 0,
    this.morale = 100,
  });

  Stage.fromJson(Map<String, dynamic> j)
    : attacker = j['attacker'] as int,
      defender = j['defender'] as int?,
      attackers = Force.fromJson(j['attackers'] as Map<String, dynamic>),
      defenders = Force.fromJson(j['defenders'] as Map<String, dynamic>),
      attackersLeft = Force.fromJson(
        j['attackersLeft'] as Map<String, dynamic>,
      ),
      defendersLeft = Force.fromJson(
        j['defendersLeft'] as Map<String, dynamic>,
      ),
      shotDown = Force.fromJson(j['shotDown'] as Map<String, dynamic>),
      batteriesLost = j['batteriesLost'] as int,
      morale = j['morale'] as int;

  final int attacker;
  final int? defender;
  final Force attackers, defenders;
  final Force attackersLeft, defendersLeft;

  /// Attackers lost to batteries before the battle, and batteries lost to
  /// their bombers.
  final Force shotDown;
  final int batteriesLost;

  /// Of the attacking fighters, in percent.
  final int morale;

  /// If nobody is left, the star stays with the defender.
  bool get attackerWon => !attackersLeft.isEmpty;
  int? get winner => attackerWon ? attacker : defender;

  Map<String, dynamic> toJson() => {
    'attacker': attacker,
    'defender': defender,
    'attackers': attackers.toJson(),
    'defenders': defenders.toJson(),
    'attackersLeft': attackersLeft.toJson(),
    'defendersLeft': defendersLeft.toJson(),
    'shotDown': shotDown.toJson(),
    'batteriesLost': batteriesLost,
    'morale': morale,
  };
}

class Upgraded extends GameEvent {
  const Upgraded(this.star, this.rate);

  final int star, rate;

  @override
  Map<String, dynamic> toJson() => {
    'type': 'upgraded',
    'star': star,
    'rate': rate,
  };
}

/// A star has got one more battery.
class Fortified extends GameEvent {
  const Fortified(this.star, this.batteries);

  final int star, batteries;

  @override
  Map<String, dynamic> toJson() => {
    'type': 'fortified',
    'star': star,
    'batteries': batteries,
  };
}

/// The people of a star have risen against its owner.
class Uprising extends GameEvent {
  const Uprising(
    this.star, {
    required this.rebels,
    required this.garrison,
    required this.left,
    required this.free,
  });

  final int star;
  final Force rebels, garrison;

  /// Of those who have won.
  final Force left;

  /// Whether the star is lost.
  final bool free;

  @override
  Map<String, dynamic> toJson() => {
    'type': 'uprising',
    'star': star,
    'rebels': rebels.toJson(),
    'garrison': garrison.toJson(),
    'left': left.toJson(),
    'free': free,
  };
}

/// A player has neither stars nor fleets any more.
class PlayerOut extends GameEvent {
  const PlayerOut(this.player);

  final int player;

  @override
  Map<String, dynamic> toJson() => {'type': 'out', 'player': player};
}
