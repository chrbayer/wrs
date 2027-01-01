import 'dart:math';

import 'package:wrs_core/wrs_core.dart';

import 'game_session.dart';
import 'lessons.dart';

/// What an exercise is about. Found out only from what the player knows.
sealed class Goal {
  const Goal();
  bool isReached(PlayerView view);
}

/// Own all of these at the same time.
class TakeStars extends Goal {
  const TakeStars(this.stars);
  final List<int> stars;

  @override
  bool isReached(PlayerView view) =>
      stars.every((id) => view.stars[id]?.owner == view.player);
}

class ReachRate extends Goal {
  const ReachRate(this.rate);
  final int rate;

  @override
  bool isReached(PlayerView view) => view.ownRate >= rate;
}

/// Be the last one left.
class Defeat extends Goal {
  const Defeat();

  @override
  bool isReached(PlayerView view) => view.winner == view.player;
}

/// The exercises, in the order they are best played. The maps are always the
/// same. The names are part of saved games.
enum Exercise {
  firstFleet(
    map: [
      StartStar('Alpha', 300, 270, rate: 3, ships: 20, owner: 0, home: true),
      StartStar('Vega', 420, 200, rate: 2, ships: 4),
      StartStar('Rigel', 520, 400, rate: 2, ships: 10),
      StartStar('Nova', 660, 250, rate: 4, ships: 40),
    ],
    goal: TakeStars([1, 2]),
    lessons: [
      Lesson.failed,
      Lesson.select,
      Lesson.aim,
      Lesson.send,
      Lesson.endRound,
      Lesson.flying,
      Lesson.taken,
    ],
  ),
  growth(
    map: [
      StartStar('Alpha', 400, 270, rate: 3, ships: 15, owner: 0, home: true),
      StartStar('Vega', 530, 200, rate: 2, ships: 6),
      StartStar('Rigel', 380, 415, rate: 2, ships: 8),
      StartStar('Sirius', 660, 330, rate: 1, ships: 4),
    ],
    goal: ReachRate(10),
    lessons: [Lesson.failed, Lesson.upgrade, Lesson.cost, Lesson.expand],
  ),
  supply(
    map: [
      StartStar('Alpha', 200, 270, rate: 4, ships: 10, owner: 0, home: true),
      StartStar('Vega', 330, 180, rate: 4, ships: 8, owner: 0),
      StartStar('Rigel', 340, 380, rate: 3, ships: 8, owner: 0),
      StartStar('Altair', 480, 280, rate: 3, ships: 12, owner: 0),
      StartStar('Nova', 625, 270, rate: 5, ships: 60),
    ],
    goal: TakeStars([4]),
    lessons: [Lesson.failed, Lesson.transfer, Lesson.gather],
  ),
  firstEnemy(
    players: 2,
    map: [
      StartStar('Alpha', 250, 270, rate: 4, ships: 25, owner: 0, home: true),
      StartStar('Vega', 390, 200, rate: 3, ships: 15, owner: 0),
      StartStar('Rigel', 520, 330, rate: 2, ships: 6),
      StartStar('Sirius', 660, 180, rate: 1, ships: 5),
      StartStar('Beta', 790, 280, rate: 2, ships: 18, owner: 1, home: true),
    ],
    goal: Defeat(),
    lessons: [Lesson.failed, Lesson.attacked, Lesson.enemy, Lesson.together],
  ),
  inFog(
    players: 2,
    fog: true,
    map: [
      StartStar('Alpha', 200, 270, rate: 4, ships: 30, owner: 0, home: true),
      StartStar('Vega', 340, 190, rate: 2, ships: 5),
      StartStar('Rigel', 360, 390, rate: 3, ships: 9),
      StartStar('Nova', 520, 250, rate: 2, ships: 7),
      StartStar('Altair', 560, 430, rate: 1, ships: 4),
      StartStar('Sirius', 700, 180, rate: 3, ships: 10),
      StartStar('Zeta', 860, 310, rate: 3, ships: 20, owner: 1, home: true),
      StartStar('Proxima', 715, 420, rate: 1, ships: 5),
    ],
    goal: TakeStars([6]),
    lessons: [
      Lesson.failed,
      Lesson.radar,
      Lesson.fog,
      Lesson.sight,
      Lesson.found,
    ],
  );

  const Exercise({
    required this.map,
    required this.goal,
    required this.lessons,
    this.players = 1,
    this.fog = false,
  });

  final List<StartStar> map;
  final Goal goal;

  /// The most urgent first.
  final List<Lesson> lessons;
  final int players;
  final bool fog;

  /// There is only one game of each.
  String get saveId => 'exercise-$name';

  Exercise? get next => values.elementAtOrNull(index + 1);

  GameState begin(int seed) => startOn(
    GameConfig(
      seed: seed,
      players: players,
      victory: Victory.conquest,
      fog: fog,
      rules: RuleSet.basic,
    ),
    map,
  );

  LocalSession start() => LocalSession(
    id: saveId,
    state: begin(Random().nextInt(1 << 32)),
    seats: [Seat.human, for (var p = 1; p < players; p++) Seat.balanced],
    training: Training(this),
  );
}

/// How far the player has come in an exercise.
class Training {
  Training(this.exercise);

  Training.fromJson(Map<String, dynamic> j)
    : exercise = Exercise.values.byName(j['exercise'] as String) {
    // Lessons of other versions are left out.
    final names = (j['known'] as List).toSet();
    known.addAll(Lesson.values.where((l) => names.contains(l.name)));
  }

  final Exercise exercise;

  /// What does not have to be said any more.
  final known = <Lesson>{};

  /// What to say now, if anything.
  Lesson? lessonFor(Situation s) {
    known.addAll(exercise.lessons.where((l) => l.isKnown(s)));
    return exercise.lessons
        .where((l) => !known.contains(l) && l.fits(s))
        .firstOrNull;
  }

  Map<String, dynamic> toJson() => {
    'exercise': exercise.name,
    'known': [for (final l in known) l.name],
  };
}
