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
    'pact' => PactNews(
      PactChange.values.byName(j['change'] as String),
      j['player'] as int,
      round: j['round'] as int?,
    ),
    'gift' => Gift(
      j['star'] as int,
      j['from'] as int,
      Force.fromJson(j['force'] as Map<String, dynamic>),
    ),
    'return' => TurnedBack(
      j['star'] as int,
      Force.fromJson(j['force'] as Map<String, dynamic>),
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
    this.helper,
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
      morale = j['morale'] as int,
      helper = j['helper'] as int?;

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

  /// The partner of the attacker who fought along.
  final int? helper;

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
    'helper': helper,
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

enum PactChange { offered, turnedDown, made, ending, over }

/// Something between the player and [player] has changed.
class PactNews extends GameEvent {
  const PactNews(this.change, this.player, {this.round});

  final PactChange change;
  final int player;

  /// The first round without the pact, if it is [PactChange.ending].
  final int? round;

  @override
  Map<String, dynamic> toJson() => {
    'type': 'pact',
    'change': change.name,
    'player': player,
    'round': round,
  };
}

/// The partner has given ships, which are now on their way.
class Gift extends GameEvent {
  const Gift(this.star, this.from, this.force);

  final int star, from;
  final Force force;

  @override
  Map<String, dynamic> toJson() => {
    'type': 'gift',
    'star': star,
    'from': from,
    'force': force.toJson(),
  };
}

/// Ships fly back, as the star belongs to the partner.
class TurnedBack extends GameEvent {
  const TurnedBack(this.star, this.force);

  final int star;
  final Force force;

  @override
  Map<String, dynamic> toJson() => {
    'type': 'return',
    'star': star,
    'force': force.toJson(),
  };
}

/// A player has neither stars nor fleets any more.
class PlayerOut extends GameEvent {
  const PlayerOut(this.player);

  final int player;

  @override
  Map<String, dynamic> toJson() => {'type': 'out', 'player': player};
}
