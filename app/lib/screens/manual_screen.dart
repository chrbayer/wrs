import 'package:material_ui/material_ui.dart';
import 'package:turn_frame_app/turn_frame_app.dart';
import 'package:wrs_core/wrs_core.dart';
import 'package:wrs_protocol/wrs_protocol.dart' show maxMissed;

import '../l10n/app_localizations.dart';

enum Chapter {
  goal(Icons.flag_outlined),
  round(Icons.update),
  controls(Icons.touch_app_outlined),
  production(Icons.factory_outlined),
  fleets(Icons.rocket_launch_outlined),
  battle(Icons.gps_fixed),
  bombers(Icons.shield_outlined),
  fog(Icons.radar),
  uprisings(Icons.local_fire_department_outlined),
  pacts(Icons.handshake_outlined),
  opponents(Icons.group_outlined),
  online(Icons.public);

  const Chapter(this.icon);
  final IconData icon;
}

/// Explains the rules. All numbers come from [Rules], so they cannot differ.
class ManualScreen extends StatelessWidget {
  const ManualScreen({super.key, this.chapter});

  /// What to begin with.
  final Chapter? chapter;

  static Future<void> open(BuildContext context, {Chapter? chapter}) =>
      Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => ManualScreen(chapter: chapter)),
      );

  static List<(Chapter, String, String)> chapters(AppLocalizations l) => [
    (Chapter.goal, l.manualGoal, l.manualGoalText),
    (Chapter.round, l.manualRound, l.manualRoundText),
    (Chapter.controls, l.manualControls, l.manualControlsText),
    (
      Chapter.production,
      l.manualProduction,
      l.manualProductionText(
        Rules.bomberRounds,
        Rules.maxRate,
        Rules.upgradeUntil,
        Rules.batteryCost,
        Rules.maxBatteries,
      ),
    ),
    (
      Chapter.fleets,
      l.manualFleets,
      l.manualFleetsText(
        Rules.freshRounds + 1,
        Rules.tiredness,
        Rules.minMorale,
      ),
    ),
    (Chapter.battle, l.manualBattle, l.manualBattleText(Rules.conquestLoss)),
    (
      Chapter.bombers,
      l.manualBombers,
      l.manualBombersText(
        Rules.batteryKills,
        Rules.bombersPerBattery,
        Rules.minRaiders,
        Rules.maxRaidLoss,
      ),
    ),
    (Chapter.fog, l.manualFog, l.manualFogText),
    (
      Chapter.uprisings,
      l.manualUprisings,
      l.manualUprisingsText(
        Rules.calmStrength,
        Rules.rebels,
        Rules.maxBatteries,
        Rules.calmRounds,
      ),
    ),
    (Chapter.pacts, l.manualPacts, l.manualPactsText(Rules.noticeRounds)),
    (Chapter.opponents, l.manualOpponents, l.manualOpponentsText),
    (Chapter.online, l.manualOnline, l.manualOnlineText(maxMissed)),
  ];

  @override
  Widget build(BuildContext context) => ManualPage(
    children: [
      for (final (id, title, text) in chapters(AppLocalizations.of(context)))
        ManualChapter(
          icon: id.icon,
          title: title,
          text: text,
          startsHere: id == chapter,
        ),
    ],
  );
}
