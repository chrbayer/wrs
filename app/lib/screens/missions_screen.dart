import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:turn_frame_app/turn_frame_app.dart';
import 'package:wrs_core/wrs_core.dart';

import '../l10n/app_localizations.dart';
import '../session/campaign.dart';
import '../session/game_session.dart';
import '../session/save_store.dart';
import '../session/training.dart';
import '../texts.dart';
import 'campaign_screen.dart';
import 'game_screen.dart';
import 'result_screen.dart' show AfterGame;
import 'scenery.dart';

/// The exercises and the campaign, and how far the player has come.
class MissionsScreen extends StatefulWidget {
  const MissionsScreen({super.key, required this.store, required this.isNew});
  final SaveStore store;

  /// Whoever is new begins with the exercises.
  final bool isNew;

  @override
  State<MissionsScreen> createState() => _MissionsScreenState();
}

class _MissionsScreenState extends State<MissionsScreen> {
  Set<Exercise> _done = const {};
  int _won = 0;

  /// The round of each that was begun, by its save. Null until it is known.
  Map<String, int>? _running;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final done = await widget.store.career.exercises();
    final won = await widget.store.career.missions();
    final saves = await widget.store.list();
    if (!mounted) return;
    setState(() {
      _done = done;
      _won = won.length;
      _running = {
        for (final s in saves)
          if (s.isExercise && !s.isOver) s.id: s.round,
      };
    });
  }

  Future<void> _play(LocalSession first) async {
    LocalSession? session = first;
    while (session != null && mounted) {
      final exercise = session.training!.exercise;
      final after = await Navigator.push(
        context,
        MaterialPageRoute<AfterGame>(
          builder: (_) => GameScreen(session: session!, store: widget.store),
        ),
      );
      session = switch (after) {
        AfterGame.again => exercise.start(),
        AfterGame.next => exercise.next?.start(),
        AfterGame.leave || null => null,
      };
    }
    await _refresh();
  }

  Future<void> _resume(Exercise exercise) async {
    final session = await widget.store.load(exercise.saveId);
    if (!mounted) return;
    if (session != null) return _play(session);
    showMessage(context, AppLocalizations.of(context).loadFailed);
  }

  Future<void> _openCampaign() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => CampaignScreen(store: widget.store),
      ),
    );
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final running = _running;
    return MissionsHome(
      isNew: widget.isNew,
      exercises: running == null
          ? null
          : MissionsArea(
              about: l.trainingIntro,
              children: [
                for (final rules in RuleSet.values)
                  MissionGroupView(
                    MissionGroup(
                      title: rules.isBasic ? l.rulesBasic : l.rulesStandard,
                      about: rules.isBasic
                          ? l.trainingBasicAbout
                          : l.trainingStandardAbout,
                      missions: [
                        for (final e in Exercise.values)
                          if (e.rules == rules) _entry(l, e, running[e.saveId]),
                      ],
                    ),
                  ),
              ],
            ),
      campaigns: running == null
          ? null
          : MissionsArea(
              about: l.campaignsIntro,
              children: [
                CampaignCard(
                  picture: const MissionScenery(Mission.brigg),
                  title: l.campaignTitle,
                  rules: l.rulesName(RuleSet.standard),
                  about: l.campaignAbout,
                  done: _won,
                  all: Mission.values.length,
                  onTap: _openCampaign,
                ),
              ],
            ),
    );
  }

  MissionEntry _entry(AppLocalizations l, Exercise e, int? round) {
    final isDone = _done.contains(e);
    return MissionEntry(
      title: l.exerciseName(e),
      picture: ExerciseScenery(e),
      number: e.index + 1,
      about: l.exerciseAbout(e),
      story: l.exerciseStory(e),
      tasks: [(text: l.exerciseTask(e), isDone: isDone)],
      remark: isDone ? l.exerciseLearned(e) : null,
      running: round == null ? null : l.roundN(round),
      onStart: (_) => _play(e.start()),
      onResume: () => _resume(e),
    );
  }
}
