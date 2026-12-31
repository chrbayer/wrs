import 'package:wrs_core/wrs_core.dart';

import 'l10n/app_localizations.dart';

extension GameTexts on AppLocalizations {
  /// [me] is called "you".
  String player(int? player, int me) => player == null
      ? neutral
      : player == me
      ? you
      : computerN(player);

  String size(GalaxySize size) => switch (size) {
    GalaxySize.small => sizeSmall,
    GalaxySize.medium => sizeMedium,
    GalaxySize.large => sizeLarge,
  };

  String goalName(Victory victory) => switch (victory.sharePercent) {
    null => goalConquest,
    final share => goalDominance(share),
  };

  String goalHint(Victory victory) => switch (victory.sharePercent) {
    null => goalConquestHint,
    final share => goalDominanceHint(share),
  };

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
        ? shipsN(force.total)
        : shipsCounted(force.total, counted);
  }

  String stageResult(Stage s, int me) => s.attackerWon
      ? s.attacker == me
            ? youTake(s.attackersLeft.total)
            : stageWon(player(s.attacker, me), s.attackersLeft.total)
      : s.defender == me
      ? youHold(s.defendersLeft.total)
      : stageLost(player(s.defender, me), s.defendersLeft.total);
}
