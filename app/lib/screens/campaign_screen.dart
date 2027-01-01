import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:turn_frame_app/turn_frame_app.dart';
import 'package:wrs_core/wrs_core.dart';

import '../l10n/app_localizations.dart';
import '../session/campaign.dart';
import '../session/career.dart';
import '../session/game_session.dart';
import '../session/save_store.dart';
import '../texts.dart';
import 'game_screen.dart';
import 'result_screen.dart' show AfterGame;
import 'scenery.dart';

/// The tasks of a mission as they stand in [view].
List<MissionTask> missionTasksOf(
  AppLocalizations l,
  MissionRun run,
  PlayerView view,
) {
  final done = run.tasks(view);
  return [
    for (final (i, text) in l.missionTasks(run.mission, run.hardness).indexed)
      (text: text, isDone: done[i]),
  ];
}

/// The story and its missions.
class CampaignScreen extends StatefulWidget {
  const CampaignScreen({super.key, required this.store});
  final SaveStore store;

  @override
  State<CampaignScreen> createState() => _CampaignScreenState();
}

class _CampaignScreenState extends State<CampaignScreen> {
  Map<Mission, MissionResult> _won = const {};

  /// The round of each that was begun, by its save. Null until it is known.
  Map<String, int>? _running;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final won = await widget.store.career.missions();
    final saves = await widget.store.list();
    if (!mounted) return;
    setState(() {
      _won = won;
      _running = {
        for (final s in saves)
          if (s.isExercise && !s.isOver) s.id: s.round,
      };
    });
  }

  bool _isOpen(Mission m) =>
      m.index == 0 ||
      _won.containsKey(m) ||
      _won.containsKey(Mission.values[m.index - 1]);

  Future<void> _play(LocalSession first) async {
    LocalSession? session = first;
    Mission? next;
    while (session != null && mounted) {
      final run = session.mission!;
      final after = await Navigator.push(
        context,
        MaterialPageRoute<AfterGame>(
          builder: (_) => GameScreen(session: session!, store: widget.store),
        ),
      );
      session = after == AfterGame.again
          ? run.mission.start(run.hardness)
          : null;
      if (after == AfterGame.next) next = run.mission.next;
    }
    await _refresh();
    if (next == null || !mounted) return;
    // Its orders are read before it begins.
    await MissionSheet.open(
      context,
      _entry(AppLocalizations.of(context), next),
    );
  }

  Future<void> _resume(Mission mission) async {
    final session = await widget.store.load(mission.saveId);
    if (!mounted) return;
    if (session?.mission != null) return _play(session!);
    showMessage(context, AppLocalizations.of(context).loadFailed);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final isDone = _won.length == Mission.values.length;
    return MissionsPage(
      title: l.campaignTitle,
      header: [
        CampaignChart(isOpen: _isOpen, isWon: _won.containsKey),
        const SizedBox(height: 16),
      ],
      intro: isDone ? l.campaignDone : l.campaignIntro,
      footer: l.campaignHint,
      groups: _running == null
          ? null
          : [
              MissionGroup(
                missions: [for (final m in Mission.values) _entry(l, m)],
              ),
            ],
    );
  }

  MissionEntry _entry(AppLocalizations l, Mission m) {
    final result = _won[m], round = _running?[m.saveId];
    final level = result?.hardness ?? Hardness.normal;
    return MissionEntry(
      title: l.missionName(m),
      sheetTitle: l.missionN(m.number, l.missionName(m)),
      picture: MissionScenery(m),
      number: m.number,
      about: l.missionAbout(m),
      note: result == null
          ? null
          : l.missionExtras(result.bonuses.length, m.bonuses.length),
      sheetNote: l.campaignTitle,
      story: l.missionBefore(m),
      tasks: [
        for (final (i, text) in l.missionTasks(m, level).indexed)
          (
            text: text,
            isDone: i == 0
                ? result != null
                : result?.bonuses.contains(i - 1) ?? false,
          ),
      ],
      remark: result == null
          ? null
          : l.missionWonOn(l.hardnessName(result.hardness)),
      running: round == null ? null : l.roundN(round),
      locked: _isOpen(m) ? null : l.missionLocked,
      levels: [
        for (final h in Hardness.values)
          (
            name: l.hardnessName(h),
            limit: switch ((m.limitOn(h), m.goalOn(h))) {
              (final rounds?, _) => l.missionLimit(rounds),
              (_, Hold(:final rounds)) => l.missionHoldTime(rounds),
              _ => null,
            },
          ),
      ],
      level: level.index,
      onStart: (level) => _play(m.start(Hardness.values[level])),
      onResume: () => _resume(m),
    );
  }
}

/// The orders of a mission while it is played.
class MissionOrders extends StatelessWidget {
  const MissionOrders(this.run, this.view, {super.key});
  final MissionRun run;
  final PlayerView view;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      scrollable: true,
      title: Text(l.missionName(run.mission)),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          Text(l.missionBefore(run.mission)),
          MissionTasks(
            [
              // Until the end, any of them may still change.
              for (final text in l.missionTasks(run.mission, run.hardness))
                (text: text, isDone: false),
            ],
            limit: switch (run.limit) {
              final rounds? => l.missionLimit(rounds),
              null => null,
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.close),
        ),
      ],
    );
  }
}
