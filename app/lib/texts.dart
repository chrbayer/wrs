import 'package:wrs_core/wrs_core.dart';

import 'l10n/app_localizations.dart';
import 'session/game_session.dart';

/// As on the map: fighters, and bombers behind a plus.
String shipsShort(Force force) => force.bombers == 0
    ? '${force.fighters}'
    : '${force.fighters}+${force.bombers}';

/// How many ships a fleet on the radar has at least.
String blipShips(BlipSize size) => switch (BlipSize.values
    .where((s) => s.index == size.index + 1)
    .firstOrNull) {
  final next? => '${size.from}–${next.from - 1}',
  null => '${size.from}+',
};

extension GameTexts on AppLocalizations {
  String player(int? player, Players all) => player == null
      ? neutral
      : all.isMe(player)
      ? you
      : all.seats[player] == Seat.human
      ? playerN(all.numberOf(player))
      : computerN(all.numberOf(player));

  /// Null means a computer of any kind.
  String seatName(Seat? seat) => switch (seat) {
    null => mixed,
    Seat.human => human,
    Seat.balanced => balanced,
    Seat.rush => rush,
    Seat.fortress => fortress,
    Seat.economy => economy,
    Seat.model => languageModel,
  };

  String size(GalaxySize size) => switch (size) {
    GalaxySize.small => sizeSmall,
    GalaxySize.medium => sizeMedium,
    GalaxySize.large => sizeLarge,
  };

  String pactNews(PactChange change, String name, int? round) =>
      switch (change) {
        PactChange.offered => pactOffered(name),
        PactChange.turnedDown => pactTurnedDown(name),
        PactChange.made => pactMade(name),
        PactChange.ending => pactEnding(name, round!),
        PactChange.over => pactOver(name),
      };

  String goalName(Victory victory) => switch (victory.sharePercent) {
    null => goalConquest,
    final share => goalDominance(share),
  };

  String goalHint(Victory victory) => switch (victory.sharePercent) {
    null => goalConquestHint,
    final share => goalDominanceHint(share),
  };

  String balanceName(Balance balance) => switch (balance) {
    Balance.aggressive => balanceAggressive,
    Balance.standard => balanceStandard,
    Balance.defensive => balanceDefensive,
  };

  String forceText(Force force) => [
    if (force.fighters > 0 || force.isEmpty) fightersN(force.fighters),
    if (force.bombers > 0) bombersN(force.bombers),
  ].join(', ');

  /// Null if there are none.
  String? batteriesAt(StarView star) => switch (star.batteries) {
    null => batteriesSome,
    0 => null,
    final n => batteriesN(n),
  };

  /// What an own star works on and when it is ready.
  String workOf(StarView star) {
    int left(int whole, int each) => (whole - star.progress + each - 1) ~/ each;
    return switch (star.production!) {
      Production.fighters => fightersEach(star.rate),
      Production.bombers => bombersIn(star.rate, left(Rules.bomberRounds, 1)),
      Production.upgrade => upgradeLeft(star.rate + 1, left(star.rate, 1)),
      Production.battery => batteryIn(
        star.batteries! + 1,
        left((star.batteries! + 1) * Rules.batteryCost, star.rate),
      ),
    };
  }

  /// What is known about the ships at a star.
  String shipsAt(StarView star, int round) {
    final force = star.force;
    if (force == null) {
      return star.owner == null
          ? shipsGuess(
              star.rate * Rules.neutralShipsLow,
              star.rate * Rules.neutralShipsHigh,
            )
          : shipsUnknown;
    }
    final counted = star.counted;
    // Neutral stars build nothing, so an old count still holds.
    return counted == null || counted == round || star.owner == null
        ? forceText(force)
        : shipsCounted(forceText(force), counted);
  }

  String stageResult(Stage s, Players all) => s.attackerWon
      ? all.isMe(s.attacker)
            ? youTake(forceText(s.attackersLeft))
            : stageWon(player(s.attacker, all), forceText(s.attackersLeft))
      : s.defender != null && all.isMe(s.defender!)
      ? youHold(forceText(s.defendersLeft))
      : stageLost(player(s.defender, all), forceText(s.defendersLeft));
}
