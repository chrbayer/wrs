import 'package:material_ui/material_ui.dart';
import 'package:wrs_core/wrs_core.dart';
import 'package:wrs_protocol/wrs_protocol.dart' show maxMissed;

import '../l10n/app_localizations.dart';

/// Explains the rules. All numbers come from [Rules], so they cannot differ.
class ManualScreen extends StatelessWidget {
  const ManualScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => const ManualScreen()),
  );

  static List<(String, String)> chapters(AppLocalizations l) => [
    (l.manualGoal, l.manualGoalText),
    (l.manualRound, l.manualRoundText),
    (l.manualControls, l.manualControlsText),
    (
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
      l.manualFleets,
      l.manualFleetsText(
        Rules.freshRounds + 1,
        Rules.tiredness,
        Rules.minMorale,
      ),
    ),
    (l.manualBattle, l.manualBattleText(Rules.conquestLoss)),
    (
      l.manualBombers,
      l.manualBombersText(
        Rules.batteryKills,
        Rules.bombersPerBattery,
        Rules.minRaiders,
        Rules.maxRaidLoss,
      ),
    ),
    (l.manualFog, l.manualFogText),
    (
      l.manualUprisings,
      l.manualUprisingsText(
        Rules.calmStrength,
        Rules.rebels,
        Rules.maxBatteries,
        Rules.calmRounds,
      ),
    ),
    (l.manualPacts, l.manualPactsText(Rules.noticeRounds)),
    (l.manualOpponents, l.manualOpponentsText),
    (l.manualOnline, l.manualOnlineText(maxMissed)),
  ];

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.manual)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              children: [
                for (final (title, text) in chapters(l))
                  ExpansionTile(
                    title: Text(title),
                    expandedAlignment: Alignment.topLeft,
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    children: [Text(text)],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
