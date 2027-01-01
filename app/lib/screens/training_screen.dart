import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:turn_frame_app/turn_frame_app.dart';
import 'package:wrs_core/wrs_core.dart';

import '../l10n/app_localizations.dart';
import '../session/game_session.dart';
import '../session/save_store.dart';
import '../session/training.dart';
import '../texts.dart';
import 'game_screen.dart';

/// What the player wants after an exercise.
enum AfterExercise { next, again }

/// The exercises and how far the player has come.
class TrainingScreen extends StatefulWidget {
  const TrainingScreen({super.key, required this.store});
  final SaveStore store;

  @override
  State<TrainingScreen> createState() => _TrainingScreenState();
}

class _TrainingScreenState extends State<TrainingScreen> {
  Set<Exercise> _done = const {};

  /// Null until it is known.
  Set<String>? _running;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final done = await widget.store.career.exercises();
    final saves = await widget.store.list();
    if (!mounted) return;
    setState(() {
      _done = done;
      _running = {
        for (final s in saves)
          if (s.isExercise && !s.isOver) s.id,
      };
    });
  }

  Future<void> _play(LocalSession first) async {
    LocalSession? session = first;
    while (session != null && mounted) {
      final exercise = session.training!.exercise;
      final after = await Navigator.push(
        context,
        MaterialPageRoute<AfterExercise>(
          builder: (_) => GameScreen(session: session!, store: widget.store),
        ),
      );
      session = switch (after) {
        AfterExercise.again => exercise.start(),
        AfterExercise.next => exercise.next?.start(),
        null => null,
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

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final running = _running;
    return MissionsPage(
      title: l.training,
      intro: l.trainingIntro,
      groups: running == null
          ? null
          : [
              for (final rules in RuleSet.values)
                (
                  title: rules.isBasic ? l.rulesBasic : l.rulesStandard,
                  missions: [
                    for (final e in Exercise.values)
                      if (e.rules == rules)
                        MissionEntry(
                          title: l.exerciseName(e),
                          about: l.exerciseAbout(e),
                          task: l.exerciseTask(e),
                          isDone: _done.contains(e),
                          isRunning: running.contains(e.saveId),
                          onStart: () => _play(e.start()),
                          onResume: () => _resume(e),
                        ),
                  ],
                ),
            ],
    );
  }
}
