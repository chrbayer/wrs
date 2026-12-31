import 'state.dart';

/// What a player is told about the last round.
sealed class GameEvent {
  const GameEvent();

  factory GameEvent.fromJson(Map<String, dynamic> j) => switch (j['type']) {
    'battle' => Battle(j['star'] as int, [
      for (final s in j['stages'] as List)
        Stage.fromJson(s as Map<String, dynamic>),
    ]),
    'upgraded' => Upgraded(j['star'] as int, j['rate'] as int),
    'out' => PlayerOut(j['player'] as int),
    final type => throw FormatException('Unknown event $type'),
  };

  Map<String, dynamic> toJson();
}

/// Everything that happened at one star, one attacker after another.
class Battle extends GameEvent {
  const Battle(this.star, this.stages);

  final int star;

  /// Never empty.
  final List<Stage> stages;

  /// Who holds the star now.
  int? get holder => stages.last.winner;

  @override
  Map<String, dynamic> toJson() => {
    'type': 'battle',
    'star': star,
    'stages': [for (final s in stages) s.toJson()],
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
      );

  final int attacker;
  final int? defender;
  final Force attackers, defenders;
  final Force attackersLeft, defendersLeft;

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

/// A player has neither stars nor fleets any more.
class PlayerOut extends GameEvent {
  const PlayerOut(this.player);

  final int player;

  @override
  Map<String, dynamic> toJson() => {'type': 'out', 'player': player};
}
