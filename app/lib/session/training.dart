import 'dart:math';

import 'package:wrs_core/wrs_core.dart';

import 'game_session.dart';
import 'lessons.dart';

/// What an exercise is about. Found out only from what the player knows.
abstract class Goal {
  const Goal();
  bool isReached(PlayerView view);

  /// Whether it cannot be reached any more, though the player is still there.
  bool isLost(PlayerView view) => false;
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

/// Take a star in one battle together with the partner.
class TakeTogether extends Goal {
  const TakeTogether();

  @override
  bool isReached(PlayerView view) => view.deeds.together > 0;

  /// Nobody needs a partner when only two are left.
  @override
  bool isLost(PlayerView view) =>
      !isReached(view) && view.alive.contains(false);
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
    others: [Seat.balanced],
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
    others: [Seat.balanced],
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
  ),

  // The rest with the standard rules.
  fortress(
    rules: RuleSet.standard,
    map: [
      StartStar('Alpha', 300, 270, rate: 5, ships: 20, owner: 0, home: true),
      StartStar('Vega', 430, 180, rate: 4, ships: 10, owner: 0),
      StartStar('Rigel', 440, 380, rate: 2, ships: 6),
      StartStar('Nova', 610, 270, rate: 4, ships: 30, batteries: 5),
    ],
    goal: TakeStars([3]),
    lessons: [Lesson.failed, Lesson.batteries, Lesson.bombers, Lesson.mixed],
  ),
  longRoad(
    rules: RuleSet.standard,
    map: [
      StartStar('Alpha', 200, 270, rate: 5, ships: 30, owner: 0, home: true),
      StartStar('Vega', 410, 200, rate: 1, ships: 4),
      StartStar('Rigel', 620, 340, rate: 1, ships: 5),
      StartStar('Nova', 840, 250, rate: 4, ships: 45),
    ],
    goal: TakeStars([3]),
    lessons: [Lesson.failed, Lesson.tired, Lesson.stopover, Lesson.rested],
  ),
  unrest(
    rules: RuleSet.standard,
    others: [Seat.balanced],
    uprisings: true,
    map: [
      StartStar('Alpha', 300, 270, rate: 5, ships: 25, owner: 0, home: true),
      StartStar('Vega', 430, 190, rate: 4, ships: 6, owner: 0),
      StartStar('Rigel', 440, 370, rate: 3, ships: 5, owner: 0),
      StartStar('Sirius', 570, 270, rate: 4, ships: 6, owner: 0),
      StartStar('Altair', 180, 360, rate: 3, ships: 5, owner: 0),
      StartStar('Beta', 1050, 280, rate: 1, ships: 15, owner: 1, home: true),
      StartStar('Nova', 720, 180, rate: 5, ships: 60),
    ],
    goal: TakeStars([0, 1, 2, 3, 4, 6]),
    lessons: [
      Lesson.rising,
      Lesson.failed,
      Lesson.danger,
      Lesson.battery,
      Lesson.garrison,
    ],
  ),
  partners(
    rules: RuleSet.standard,
    // The red one never agrees to a pact.
    others: [Seat.economy, Seat.balanced],
    pacts: true,
    map: [
      StartStar('Alpha', 250, 180, rate: 4, ships: 30, owner: 0, home: true),
      StartStar('Vega', 430, 260, rate: 2, ships: 20, owner: 0),
      StartStar('Gamma', 200, 470, rate: 4, ships: 30, owner: 2, home: true),
      StartStar('Rigel', 330, 490, rate: 2, ships: 10, owner: 2),
      StartStar('Altair', 500, 390, rate: 2, ships: 25),
      StartStar('Nova', 570, 240, rate: 3, ships: 30),
      StartStar('Sirius', 720, 340, rate: 3, ships: 20, owner: 1),
      StartStar('Beta', 860, 300, rate: 5, ships: 15, owner: 1, home: true),
    ],
    goal: TakeTogether(),
    lessons: [
      Lesson.failed,
      Lesson.attacked,
      Lesson.offer,
      Lesson.offered,
      Lesson.allied,
      Lesson.joint,
    ],
  );

  const Exercise({
    required this.map,
    required this.goal,
    required this.lessons,
    this.others = const [],
    this.rules = RuleSet.basic,
    this.fog = false,
    this.uprisings = false,
    this.pacts = false,
  });

  final List<StartStar> map;
  final Goal goal;

  /// The most urgent first.
  final List<Lesson> lessons;

  /// Who plays besides the player, if anybody.
  final List<Seat> others;
  final RuleSet rules;
  final bool fog, uprisings, pacts;

  int get players => 1 + others.length;

  /// There is only one game of each.
  String get saveId => 'exercise-$name';

  Exercise? get next => values.elementAtOrNull(index + 1);

  GameState begin(int seed) => startOn(
    GameConfig(
      seed: seed,
      players: players,
      victory: Victory.conquest,
      fog: fog,
      rules: rules,
      uprisings: uprisings,
      pacts: pacts,
    ),
    map,
  );

  LocalSession start() => LocalSession(
    id: saveId,
    state: begin(Random().nextInt(1 << 32)),
    seats: [Seat.human, ...others],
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
