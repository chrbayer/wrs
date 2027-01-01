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
    'transfer' => SetTransfer(j['star'] as int, switch (j['transfer']) {
      final Map<String, dynamic> t => Transfer.fromJson(t),
      _ => null,
    }),
    'offer' => OfferPact(j['to'] as int, vision: j['vision'] as bool),
    'revoke' => RevokeOffer(j['other'] as int),
    'end' => const EndPact(),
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

/// Sends the ships of a star to another one from now on, or no longer.
class SetTransfer extends Command {
  const SetTransfer(this.star, this.transfer);

  final int star;
  final Transfer? transfer;

  @override
  Map<String, dynamic> toJson() => {
    'type': 'transfer',
    'star': star,
    'transfer': transfer?.toJson(),
  };
}

/// Offers a pact to another player. If both do so, they have one; accepting
/// is offering back.
class OfferPact extends Command {
  const OfferPact(this.to, {required this.vision});

  final int to;

  /// Only if both want it, they share what they see.
  final bool vision;

  @override
  Map<String, dynamic> toJson() => {
    'type': 'offer',
    'to': to,
    'vision': vision,
  };
}

/// Takes back the own offer to another player or turns theirs down.
class RevokeOffer extends Command {
  const RevokeOffer(this.other);

  final int other;

  @override
  Map<String, dynamic> toJson() => {'type': 'revoke', 'other': other};
}

/// Gives notice.
class EndPact extends Command {
  const EndPact();

  @override
  Map<String, dynamic> toJson() => {'type': 'end'};
}

/// Why a command is not possible.
enum Violation {
  /// Does not exist with the rules of this game.
  notInRules,
  gameOver,
  unknownStar,
  notYourStar,
  sameStar,
  noShips,
  notEnoughShips,
  fullyUpgraded,
  fullyFortified,
  noPact,
}
