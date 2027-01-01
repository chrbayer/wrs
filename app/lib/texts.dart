import 'package:turn_frame_app/turn_frame_app.dart'
    show Award, AwardGroup, CareerNumbers, FrameLocalizations;
import 'package:wrs_core/wrs_core.dart';
import 'package:wrs_protocol/wrs_protocol.dart'
    show Notice, NoticeKind, ServerError;

import 'l10n/app_localizations.dart';
import 'session/career.dart';
import 'session/game_session.dart';
import 'session/lessons.dart';
import 'session/campaign.dart';
import 'session/training.dart';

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
  String missionName(Mission m) => switch (m) {
    Mission.silence => msSilence,
    Mission.brigg => msBrigg,
    Mission.passage => msPassage,
    Mission.hunger => msHunger,
    Mission.oriel => msOriel,
    Mission.skarn => msSkarn,
    Mission.nightfall => msNightfall,
  };

  String missionAbout(Mission m) => switch (m) {
    Mission.silence => msSilenceAbout,
    Mission.brigg => msBriggAbout,
    Mission.passage => msPassageAbout,
    Mission.hunger => msHungerAbout,
    Mission.oriel => msOrielAbout,
    Mission.skarn => msSkarnAbout,
    Mission.nightfall => msNightfallAbout,
  };

  String missionBefore(Mission m) => switch (m) {
    Mission.silence => msSilenceBefore,
    Mission.brigg => msBriggBefore,
    Mission.passage => msPassageBefore,
    Mission.hunger => msHungerBefore,
    Mission.oriel => msOrielBefore,
    Mission.skarn => msSkarnBefore,
    Mission.nightfall => msNightfallBefore,
  };

  String missionAfter(Mission m) => switch (m) {
    Mission.silence => msSilenceAfter,
    Mission.brigg => msBriggAfter,
    Mission.passage => msPassageAfter,
    Mission.hunger => msHungerAfter,
    Mission.oriel => msOrielAfter,
    Mission.skarn => msSkarnAfter,
    Mission.nightfall => msNightfallAfter,
  };

  String missionGoal(Mission m, Hardness hardness) => switch (m) {
    Mission.silence => msSilenceGoal,
    Mission.brigg => msBriggGoal((m.goalOn(hardness) as Hold).rounds),
    Mission.passage => msPassageGoal,
    Mission.hunger => msHungerGoal((m.goal as ReachRate).rate),
    Mission.oriel => msOrielGoal,
    Mission.skarn => msSkarnGoal,
    Mission.nightfall => msNightfallGoal,
  };

  /// The goal and what can be done besides.
  List<String> missionTasks(Mission m, Hardness hardness) => [
    missionGoal(m, hardness),
    for (final b in m.bonuses)
      switch (b) {
        Within(:final rounds) => bonusWithin(rounds),
        LoseNone() => bonusLoseNone,
        OwnToo(:final stars) => bonusOwnToo(
          namesOf([for (final id in stars) m.map[id].name]),
        ),
        FewLosses(:final ships) => bonusFewLosses(ships),
        Destroy(:final ships) => bonusDestroy(ships),
        Together() => bonusTogether,
        Spare() => bonusSpare,
      },
  ];

  String namesOf(List<String> names) => names.length < 2
      ? names.join()
      : namesAnd(names.take(names.length - 1).join(', '), names.last);

  String hardnessName(Hardness hardness) => switch (hardness) {
    Hardness.easy => levelEasy,
    Hardness.normal => levelNormal,
    Hardness.hard => levelHard,
  };

  String exerciseName(Exercise e) => switch (e) {
    Exercise.firstFleet => exFirstFleet,
    Exercise.growth => exGrowth,
    Exercise.supply => exSupply,
    Exercise.firstEnemy => exFirstEnemy,
    Exercise.inFog => exInFog,
    Exercise.fortress => exFortress,
    Exercise.longRoad => exLongRoad,
    Exercise.unrest => exUnrest,
    Exercise.partners => exPartners,
  };

  String exerciseAbout(Exercise e) => switch (e) {
    Exercise.firstFleet => exFirstFleetAbout,
    Exercise.growth => exGrowthAbout,
    Exercise.supply => exSupplyAbout,
    Exercise.firstEnemy => exFirstEnemyAbout,
    Exercise.inFog => exInFogAbout,
    Exercise.fortress => exFortressAbout,
    Exercise.longRoad => exLongRoadAbout,
    Exercise.unrest => exUnrestAbout,
    Exercise.partners => exPartnersAbout,
  };

  String exerciseStory(Exercise e) => switch (e) {
    Exercise.firstFleet => exFirstFleetStory,
    Exercise.growth => exGrowthStory,
    Exercise.supply => exSupplyStory,
    Exercise.firstEnemy => exFirstEnemyStory,
    Exercise.inFog => exInFogStory,
    Exercise.fortress => exFortressStory,
    Exercise.longRoad => exLongRoadStory,
    Exercise.unrest => exUnrestStory,
    Exercise.partners => exPartnersStory,
  };

  String exerciseTask(Exercise e) => switch (e) {
    Exercise.firstFleet => exFirstFleetTask,
    Exercise.growth => exGrowthTask((e.goal as ReachRate).rate),
    Exercise.supply => exSupplyTask,
    Exercise.firstEnemy => exFirstEnemyTask,
    Exercise.inFog => exInFogTask,
    Exercise.fortress => exFortressTask,
    Exercise.longRoad => exLongRoadTask,
    Exercise.unrest => exUnrestTask,
    Exercise.partners => exPartnersTask,
  };

  String exerciseLearned(Exercise e) => switch (e) {
    Exercise.firstFleet => exFirstFleetDone,
    Exercise.growth => exGrowthDone,
    Exercise.supply => exSupplyDone,
    Exercise.firstEnemy => exFirstEnemyDone,
    Exercise.inFog => exInFogDone,
    Exercise.fortress => exFortressDone,
    Exercise.longRoad => exLongRoadDone,
    Exercise.unrest => exUnrestDone,
    Exercise.partners => exPartnersDone,
  };

  String lesson(Lesson lesson, {required bool mouse}) => switch (lesson) {
    Lesson.failed => lessonFailed,
    Lesson.attacked => lessonAttacked,
    Lesson.radar => lessonRadar,
    Lesson.select => lessonSelect('$mouse'),
    Lesson.aim => lessonAim('$mouse'),
    Lesson.send => lessonSend,
    Lesson.endRound => lessonEndRound,
    Lesson.flying => lessonFlying,
    Lesson.taken => lessonTaken,
    Lesson.upgrade => lessonUpgrade,
    Lesson.cost => lessonCost(Rules.upgradeUntil),
    Lesson.expand => lessonExpand,
    Lesson.transfer => lessonTransfer,
    Lesson.gather => lessonGather,
    Lesson.enemy => lessonEnemy(Balance.standard.defense),
    Lesson.together => lessonTogether,
    Lesson.fog => lessonFog,
    Lesson.sight => lessonSight,
    Lesson.found => lessonFound,
    Lesson.rising => lessonRising,
    Lesson.batteries => lessonBatteries(Rules.batteryKills),
    Lesson.bombers => lessonBombers(Rules.bombersPerBattery),
    Lesson.mixed => lessonMixed,
    Lesson.tired => lessonTired(
      Rules.freshRounds + 1,
      Rules.tiredness,
      Rules.minMorale,
    ),
    Lesson.stopover => lessonStopover,
    Lesson.rested => lessonRested,
    Lesson.danger => lessonDanger,
    Lesson.battery => lessonBattery(Rules.maxBatteries),
    Lesson.garrison => lessonGarrison(Rules.rebels),
    Lesson.offer => lessonOffer,
    Lesson.offered => lessonOffered,
    Lesson.allied => lessonAllied,
    Lesson.joint => lessonJoint,
  };

  Award award(Medal m, int progress) {
    final (title, hint) = switch (m) {
      Medal.firstStar => (mdFirstStar, mdFirstStarHint),
      Medal.firstWin => (mdFirstWin, mdFirstWinHint),
      Medal.tenWins => (mdTenWins, mdTenWinsHint(m.goal)),
      Medal.hundredStars => (mdHundredStars, mdHundredStarsHint(m.goal)),
      Medal.quickWin => (mdQuickWin, mdQuickWinHint(Medal.quickRounds)),
      Medal.unbeaten => (mdUnbeaten, mdUnbeatenHint),
      Medal.threeRivals => (mdThreeRivals, mdThreeRivalsHint),
      Medal.largeGalaxy => (mdLargeGalaxy, mdLargeGalaxyHint),
      Medal.allRules => (mdAllRules, mdAllRulesHint),
      Medal.allCharacters => (mdAllCharacters, mdAllCharactersHint),
      Medal.humanWin => (mdHumanWin, mdHumanWinHint),
      Medal.fortress => (mdFortress, mdFortressHint(Rules.maxBatteries)),
      Medal.calm => (mdCalm, mdCalmHint),
      Medal.partners => (mdPartners, mdPartnersHint),
      Medal.basicTraining => (mdBasicTraining, mdBasicTrainingHint),
      Medal.allTraining => (mdAllTraining, mdAllTrainingHint(m.goal)),
      Medal.campaign => (mdCampaign, mdCampaignHint(m.goal)),
      Medal.campaignExtras => (mdCampaignAll, mdCampaignAllHint(m.goal)),
    };
    return Award(title: title, hint: hint, progress: progress, goal: m.goal);
  }

  List<AwardGroup> awardGroups(Map<Medal, int> medals) {
    List<Award> where(bool Function(Medal) test) => [
      for (final MapEntry(key: m, value: progress) in medals.entries)
        if (test(m)) award(m, progress),
    ];
    return [
      (
        title: awardsGames,
        awards: where(
          (m) => !m.isForStandard && !m.isForTraining && !m.isForCampaign,
        ),
      ),
      (title: awardsStandard, awards: where((m) => m.isForStandard)),
      (title: training, awards: where((m) => m.isForTraining)),
      (title: campaign, awards: where((m) => m.isForCampaign)),
    ];
  }

  String rivalName(Rival rival) => switch (rival) {
    Rival.balanced => seatName(Seat.balanced),
    Rival.rush => seatName(Seat.rush),
    Rival.fortress => seatName(Seat.fortress),
    Rival.economy => seatName(Seat.economy),
    Rival.computer => computerAny,
    Rival.human => human,
  };

  CareerNumbers careerNumbers(FrameLocalizations f, List<Outcome> games) {
    List<(String, String)> scores<T>(
      List<T> kinds,
      String Function(T) name,
      bool Function(Outcome, T) belongs,
    ) => [
      for (final kind in kinds)
        if (games.where((g) => belongs(g, kind)) case final some
            when some.isNotEmpty)
          (
            name(kind),
            f.careerScore(
              some.where((g) => g.won).length,
              some.where((g) => !g.won).length,
            ),
          ),
    ];
    String sum(int Function(Deeds) what) =>
        '${games.fold(0, (sum, g) => sum + what(g.deeds))}';
    final won = games.where((g) => g.won).length;
    return CareerNumbers(
      won: won,
      lost: games.length - won,
      groups: [
        (
          title: rules,
          lines: scores(RuleSet.values, rulesName, (g, r) => g.rules == r),
        ),
        (
          title: careerRivals,
          lines: scores(
            Rival.values,
            rivalName,
            (g, r) => g.rivals.contains(r),
          ),
        ),
        (
          title: careerDeeds,
          lines: [
            (careerStars, sum((d) => d.taken)),
            (careerFights, sum((d) => d.attacksWon + d.defencesWon)),
            (careerDestroyed, sum((d) => d.destroyed)),
          ],
        ),
      ],
    );
  }

  String player(int? player, Players all) => player == null
      ? neutral
      : all.isMe(player)
      ? you
      : playerName(player, all);

  /// Also for the player of this device, if they have given a name.
  String playerName(int player, Players all) => switch (all.names?[player]) {
    final name? when name.isNotEmpty => name,
    _ when all.isMe(player) => you,
    _ when all.seats[player] == Seat.human => playerN(all.numberOf(player)),
    _ => computerN(all.numberOf(player)),
  };

  /// Null means a computer of any kind.
  String seatName(Seat? seat) =>
      seat == Seat.human ? human : computerKind(seatKind(seat));

  /// The same without the word "computer", where there is little room.
  String seatKind(Seat? seat) => switch (seat) {
    null => mixed,
    Seat.human => human,
    Seat.balanced => balanced,
    Seat.rush => rush,
    Seat.fortress => fortress,
    Seat.economy => economy,
  };

  String serverError(ServerError error) => switch (error) {
    ServerError.version => srvVersion,
    ServerError.wrongPassword => srvPassword,
    ServerError.unknownCode => srvUnknownCode,
    ServerError.unknownTicket => srvUnknownTicket,
    ServerError.tooLate => srvTooLate,
    ServerError.serverFull => srvFull,
    ServerError.tooManyAttempts => srvTooMany,
    ServerError.replaced => srvReplaced,
    ServerError.badRequest ||
    ServerError.notAllowed ||
    ServerError.internal => srvOther,
  };

  /// How long a round may take.
  String limit(int? seconds) => switch (seconds) {
    null => limitNone,
    final s when s >= 2 * 86400 => limitDays(s ~/ 86400),
    final s when s >= 3600 => limitHours(s ~/ 3600),
    final s => limitMinutes(s ~/ 60),
  };

  /// Time left, as short as possible.
  String timeLeft(Duration left) => left.inHours >= 48
      ? leftDays(left.inDays)
      : left.inMinutes >= 60
      ? leftHours(left.inHours)
      : left.inSeconds >= 60
      ? leftMinutes(left.inMinutes)
      : leftSeconds(left.inSeconds);

  String notice(Notice notice, Players all) {
    final me = all.isMe(notice.seat), name = player(notice.seat, all);
    return switch (notice.kind) {
      NoticeKind.newTicket => noticeNewTicket(name),
      NoticeKind.missedRound => me ? noticeMissedYou : noticeMissed(name),
      NoticeKind.away => me ? computerForYou : noticeAway(name),
      NoticeKind.returned => me ? noticeReturnedYou : noticeReturned(name),
    };
  }

  /// The settings of a game in one line.
  String settings(ViewConfig config) => [
    rulesName(config.rules),
    size(config.size),
    goalName(config.victory),
    '$balance: ${balanceName(config.balance)}',
    if (config.fog) fog,
    if (config.uprisings) uprisings,
    if (config.pacts && config.players > 2) pacts,
  ].join(' · ');

  String rulesName(RuleSet rules) => switch (rules) {
    RuleSet.basic => rulesBasic,
    RuleSet.standard => rulesStandard,
  };

  String rulesHint(RuleSet rules) => switch (rules) {
    RuleSet.basic => rulesBasicHint,
    RuleSet.standard => rulesStandardHint,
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
  String? batteriesAt(StarView star) =>
      star.batteries == 0 ? null : batteriesN(star.batteries);

  /// What an own star works on and when it is ready.
  String workOf(StarView star) {
    int left(int whole, int each) => (whole - star.progress + each - 1) ~/ each;
    return switch (star.production!) {
      Production.fighters => fightersEach(star.rate),
      Production.bombers => bombersIn(star.rate, left(Rules.bomberRounds, 1)),
      Production.upgrade => upgradeLeft(star.rate + 1, left(star.rate, 1)),
      Production.battery => batteryIn(
        star.batteries + 1,
        left((star.batteries + 1) * Rules.batteryCost, star.rate),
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
