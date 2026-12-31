import 'state.dart';

/// One order of a player. All orders of a round are given at its beginning and
/// carried out together with those of the others.
sealed class Command {
  const Command();

  factory Command.fromJson(Map<String, dynamic> j) => switch (j['type']) {
    'send' => SendFleet(
      j['from'] as int,
      j['to'] as int,
      Force.fromJson(j['force'] as Map<String, dynamic>),
    ),
    'produce' => SetProduction(
      j['star'] as int,
      Production.values.byName(j['production'] as String),
    ),
    final type => throw FormatException('Unknown command $type'),
  };

  Map<String, dynamic> toJson();
}

class SendFleet extends Command {
  const SendFleet(this.from, this.to, this.force);

  final int from, to;
  final Force force;

  @override
  Map<String, dynamic> toJson() => {
    'type': 'send',
    'from': from,
    'to': to,
    'force': force.toJson(),
  };
}

class SetProduction extends Command {
  const SetProduction(this.star, this.production);

  final int star;
  final Production production;

  @override
  Map<String, dynamic> toJson() => {
    'type': 'produce',
    'star': star,
    'production': production.name,
  };
}

/// Why a command is not possible.
enum Violation {
  gameOver,
  unknownStar,
  notYourStar,
  sameStar,
  noShips,
  notEnoughShips,
  fullyUpgraded,
  fullyFortified,
}
