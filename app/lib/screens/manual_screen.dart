import 'package:material_ui/material_ui.dart';
import 'package:turn_frame_app/turn_frame_app.dart';
import 'package:wrs_core/wrs_core.dart';
import 'package:wrs_protocol/wrs_protocol.dart' show maxMissed;

import '../l10n/app_localizations.dart';
import 'manual_pictures.dart';

enum Chapter {
  goal(Icons.flag_outlined),
  rules(Icons.tune),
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
  const ManualScreen({super.key, this.chapter, this.config});

  /// What to begin with.
  final Chapter? chapter;

  /// Of the running game. Then only what it has is explained.
  final ViewConfig? config;

  static Future<void> open(
    BuildContext context, {
    Chapter? chapter,
    ViewConfig? config,
    Music? music,
  }) async {
    music?.beginReading();
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ManualScreen(chapter: chapter, config: config),
      ),
    );
    music?.endReading();
  }

  static List<(Chapter, String, String)> chapters(
    AppLocalizations l, [
    ViewConfig? config,
  ]) {
    bool has(Chapter chapter) => switch (chapter) {
      _ when config == null => true,
      Chapter.bombers => !config.rules.isBasic,
      Chapter.fog => config.fog,
      Chapter.uprisings => config.uprisings,
      Chapter.pacts => config.pacts && config.players > 2,
      _ => true,
    };
    return [
      for (final c in _all(
        l,
        (config?.rules ?? RuleSet.standard).name,
        has(Chapter.uprisings),
      ))
        if (has(c.$1)) c,
    ];
  }

  static List<(Chapter, String, String)> _all(
    AppLocalizations l,
    String rules,
    bool uprisings,
  ) => [
    (Chapter.goal, l.manualGoal, l.manualGoalText),
    (Chapter.rules, l.manualRules, l.manualRulesText),
    (Chapter.round, l.manualRound, l.manualRoundText('$uprisings')),
    (Chapter.controls, l.manualControls, l.manualControlsText),
    (
      Chapter.production,
      l.manualProduction,
      l.manualProductionText(
        rules,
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
        rules,
        Rules.freshRounds + 1,
        Rules.tiredness,
        Rules.minMorale,
      ),
    ),
    (
      Chapter.battle,
      l.manualBattle,
      l.manualBattleText(rules, Rules.conquestLoss),
    ),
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
    (Chapter.fog, l.manualFog, l.manualFogText(rules)),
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
    (Chapter.opponents, l.manualOpponents, l.manualOpponentsText(rules)),
    (Chapter.online, l.manualOnline, l.manualOnlineText(maxMissed)),
  ];

  @override
  Widget build(BuildContext context) => ManualPage(
    children: [
      for (final (id, title, text) in chapters(
        AppLocalizations.of(context),
        config,
      ))
        ManualChapter(
          icon: id.icon,
          title: title,
          text: text,
          startsHere: id == chapter,
          picture: ManualPicture(
            id,
            basic: config?.rules.isBasic ?? false,
            uprisings: config?.uprisings ?? true,
          ),
        ),
    ],
  );
}
