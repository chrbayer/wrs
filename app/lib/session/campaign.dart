import 'dart:math';

import 'package:wrs_core/wrs_core.dart';

import 'game_session.dart';
import 'training.dart';

/// How hard a mission is played. The names are part of saved games.
enum Hardness {
  easy(ships: 75, time: 130),
  normal(ships: 100, time: 100),
  hard(ships: 125, time: 80);

  const Hardness({required this.ships, required this.time});

  /// What the opponents begin with, and the rounds there are, in percent.
  final int ships, time;

  int _limit(int rounds) => (rounds * time / 100).round();

  /// Whoever has to hold out does so for longer when it is hard.
  int _hold(int rounds) => (rounds * (200 - time) / 100).round();
}

/// Still own all of these after so many rounds.
class Hold extends Goal {
  const Hold(this.stars, this.rounds);
  final List<int> stars;
  final int rounds;

  bool _has(PlayerView view) =>
      stars.every((id) => view.stars[id]?.owner == view.player);

  @override
  bool isReached(PlayerView view) => view.round > rounds && _has(view);

  @override
  bool isLost(PlayerView view) => !_has(view);
}

/// Drive another player out of all of these, no matter who takes them.
class Free extends Goal {
  const Free(this.stars, this.from);
  final List<int> stars;
  final int from;

  /// Those that are left to do.
  Iterable<int> left(PlayerView view) =>
      stars.where((id) => view.stars[id]?.owner == from);

  @override
  bool isReached(PlayerView view) => left(view).isEmpty;
}

/// Another player loses their last star.
class Topple extends Goal {
  const Topple(this.player);
  final int player;

  @override
  bool isReached(PlayerView view) => !view.alive[player];
}

/// What can be done besides. Counts if it is true once the goal is reached.
sealed class Bonus {
  const Bonus();
  bool isDone(PlayerView view);
}

class Within extends Bonus {
  const Within(this.rounds);
  final int rounds;

  @override
  bool isDone(PlayerView view) => view.round <= rounds + 1;
}

/// Never lose a star, neither to others nor to an uprising.
class LoseNone extends Bonus {
  const LoseNone();

  @override
  bool isDone(PlayerView view) => view.deeds.lost == 0;
}

/// Own these at the end as well.
class OwnToo extends Bonus {
  const OwnToo(this.stars);
  final List<int> stars;

  @override
  bool isDone(PlayerView view) =>
      stars.every((id) => view.stars[id]?.owner == view.player);
}

/// Lose no more ships than this.
class FewLosses extends Bonus {
  const FewLosses(this.ships);
  final int ships;

  @override
  bool isDone(PlayerView view) => view.deeds.shipsLost <= ships;
}

class Destroy extends Bonus {
  const Destroy(this.ships);
  final int ships;

  @override
  bool isDone(PlayerView view) => view.deeds.destroyed >= ships;
}

/// Take a star in one battle together with the partner.
class Together extends Bonus {
  const Together();

  @override
  bool isDone(PlayerView view) => view.deeds.together > 0;
}

/// The partner is still there.
class Spare extends Bonus {
  const Spare(this.player);
  final int player;

  @override
  bool isDone(PlayerView view) => view.alive[player];
}

/// The missions of the story, in the order they are played. The maps are
/// always the same. The names are stored.
enum Mission {
  /// Look for what has happened in the fog.
  silence(
    map: [
      StartStar('Mira', 200, 300, rate: 4, ships: 24, owner: 0, home: true),
      StartStar('Halden', 345, 185, rate: 2, ships: 6),
      StartStar('Lund', 375, 410, rate: 2, ships: 8),
      StartStar('Tarn', 560, 215, rate: 2, ships: 12, owner: 1),
      StartStar('Esk', 620, 420, rate: 2, ships: 14, owner: 1),
      StartStar('Orm', 770, 290, rate: 2, ships: 10),
    ],
    goal: TakeStars([3, 4]),
    limit: 28,
    bonuses: [Within(12), LoseNone()],
  ),

  /// Batteries and reinforcements against somebody stronger.
  brigg(
    others: [Seat.rush],
    map: [
      StartStar('Brigg', 640, 280, rate: 4, ships: 32, owner: 0, batteries: 2),
      StartStar('Sund', 500, 410, rate: 3, ships: 14, owner: 0),
      StartStar('Fenn', 490, 150, rate: 3, ships: 12, owner: 0),
      StartStar('Mira', 310, 290, rate: 4, ships: 16, owner: 0, home: true),
      StartStar('Korr', 830, 170, rate: 4, ships: 23, owner: 1),
      StartStar('Varr', 850, 400, rate: 4, ships: 23, owner: 1),
      StartStar('Ost', 1090, 280, rate: 3, ships: 14, owner: 1, home: true),
    ],
    goal: Hold([0], 20),
    bonuses: [
      OwnToo([1, 2]),
      Destroy(80),
    ],
  ),

  /// Far away, with little time and little ones to rest on.
  passage(
    others: [Seat.fortress],
    map: [
      StartStar('Brigg', 130, 300, rate: 5, ships: 36, owner: 0, home: true),
      StartStar('Sund', 270, 170, rate: 3, ships: 12, owner: 0),
      StartStar('Klamm', 440, 330, rate: 1, ships: 5),
      StartStar('Trift', 640, 190, rate: 1, ships: 6),
      StartStar('Scharn', 850, 340, rate: 1, ships: 7),
      StartStar('Holm', 1050, 210, rate: 2, ships: 24, owner: 1),
      StartStar('Werft', 1200, 360, rate: 2, ships: 14, owner: 1, home: true),
    ],
    goal: TakeStars([5]),
    limit: 32,
    bonuses: [Within(25), FewLosses(70)],
  ),

  /// Strong, but not loved.
  hunger(
    others: [Seat.economy],
    uprisings: true,
    map: [
      StartStar('Brigg', 250, 290, rate: 4, ships: 20, owner: 0, home: true),
      StartStar('Holm', 400, 160, rate: 4, ships: 10, owner: 0),
      StartStar('Werft', 420, 400, rate: 3, ships: 10, owner: 0),
      StartStar('Sund', 110, 170, rate: 3, ships: 8, owner: 0),
      StartStar('Aue', 570, 270, rate: 3, ships: 8, owner: 0),
      StartStar('Kamp', 720, 150, rate: 4, ships: 30),
      StartStar('Moor', 730, 400, rate: 3, ships: 22),
      StartStar('Korr', 1080, 280, rate: 2, ships: 18, owner: 1, home: true),
    ],
    goal: ReachRate(28),
    limit: 24,
    bonuses: [
      Within(16),
      OwnToo([0, 1, 2, 3, 4]),
    ],
  ),

  /// Nobody can do it alone.
  oriel(
    others: [Seat.economy, Seat.balanced],
    pacts: true,
    map: [
      StartStar('Aue', 240, 170, rate: 4, ships: 30, owner: 0, home: true),
      StartStar('Kamp', 475, 265, rate: 3, ships: 16, owner: 0),
      StartStar('Oriel', 230, 450, rate: 4, ships: 30, owner: 2, home: true),
      StartStar('Lind', 385, 500, rate: 2, ships: 14, owner: 2),
      StartStar('Anker', 580, 370, rate: 3, ships: 38, owner: 1, batteries: 2),
      StartStar('Vell', 640, 150, rate: 3, ships: 24, owner: 1),
      StartStar('Grat', 800, 440, rate: 3, ships: 24, owner: 1),
      StartStar('Varr', 850, 220, rate: 4, ships: 22, owner: 1, home: true),
    ],
    goal: Free([4, 5, 6], 1),
    limit: 40,
    bonuses: [Together(), FewLosses(80)],
  ),

  /// Two belts of batteries.
  skarn(
    others: [Seat.fortress],
    map: [
      StartStar('Anker', 260, 290, rate: 5, ships: 30, owner: 0, home: true),
      StartStar('Kamp', 390, 150, rate: 4, ships: 16, owner: 0),
      StartStar('Grat', 410, 420, rate: 4, ships: 16, owner: 0),
      StartStar('Wall', 600, 200, rate: 2, ships: 18, owner: 1, batteries: 3),
      StartStar('Zinne', 620, 400, rate: 2, ships: 18, owner: 1, batteries: 3),
      StartStar(
        'Skarn',
        800,
        290,
        rate: 4,
        ships: 34,
        owner: 1,
        batteries: 5,
        home: true,
      ),
    ],
    goal: TakeStars([5]),
    limit: 34,
    bonuses: [Within(18), FewLosses(60)],
  ),

  /// Together against the last one.
  nightfall(
    others: [Seat.balanced, Seat.balanced],
    pacts: true,
    allied: true,
    map: [
      StartStar('Skarn', 260, 180, rate: 5, ships: 44, owner: 0, home: true),
      StartStar('Zinne', 400, 290, rate: 3, ships: 20, owner: 0),
      StartStar('Anker', 130, 310, rate: 4, ships: 14, owner: 0),
      StartStar('Oriel', 280, 480, rate: 4, ships: 26, owner: 2, home: true),
      StartStar('Lind', 430, 440, rate: 3, ships: 12, owner: 2),
      StartStar('Saum', 560, 160, rate: 2, ships: 10),
      StartStar('Dorn', 620, 380, rate: 3, ships: 14),
      StartStar('Kessel', 760, 220, rate: 2, ships: 18, owner: 1, batteries: 2),
      StartStar('Hort', 800, 440, rate: 3, ships: 16, owner: 1, batteries: 1),
      StartStar('Asche', 960, 140, rate: 2, ships: 10, owner: 1),
      StartStar(
        'Nachtfall',
        1010,
        330,
        rate: 5,
        ships: 30,
        owner: 1,
        batteries: 3,
        home: true,
      ),
    ],
    goal: Topple(1),
    limit: 70,
    bonuses: [Within(50), Spare(2)],
  );

  const Mission({
    required this.map,
    required this.goal,
    required this.bonuses,
    this.limit,
    this.others = const [Seat.balanced],
    this.uprisings = false,
    this.pacts = false,
    this.allied = false,
  });

  final List<StartStar> map;
  final Goal goal;
  final List<Bonus> bonuses;

  /// Rounds there are when it is played normally, if there is a hurry.
  final int? limit;

  final List<Seat> others;
  final bool uprisings, pacts;

  /// Whether the first and the last player begin as partners.
  final bool allied;

  int get number => index + 1;
  int get players => 1 + others.length;
  Mission? get next => values.elementAtOrNull(index + 1);

  /// There is only one game of each.
  String get saveId => 'mission-$name';

  Goal goalOn(Hardness hardness) => switch (goal) {
    Hold(:final stars, :final rounds) => Hold(stars, hardness._hold(rounds)),
    final other => other,
  };

  int? limitOn(Hardness hardness) =>
      limit == null ? null : hardness._limit(limit!);

  GameState begin(int seed, Hardness hardness) => startOn(
    GameConfig(
      seed: seed,
      players: players,
      uprisings: uprisings,
      pacts: pacts,
    ),
    [
      for (final s in map)
        StartStar(
          s.name,
          s.x,
          s.y,
          rate: s.rate,
          ships: s.owner == 1 ? s.ships * hardness.ships ~/ 100 : s.ships,
          owner: s.owner,
          batteries: s.batteries,
          home: s.home,
        ),
    ],
    // The orders say where to go, and who could help. Nobody knows yet what
    // has happened to the silent stars.
    known: {
      for (final (i, s) in map.indexed)
        if (switch (goal) {
          TakeStars(:final stars) || Free(:final stars) => stars.contains(i),
          _ => s.owner == 1 && s.home,
        })
          i: this == silence ? null : s.owner
        else if (s.owner == 2 && s.home)
          i: 2,
    },
    pacts: [if (allied) Pact(0, players - 1, vision: true)],
  );

  LocalSession start(Hardness hardness) => LocalSession(
    id: saveId,
    state: begin(Random().nextInt(1 << 32), hardness),
    seats: [Seat.human, ...others],
    names: const ['', 'Korvath', 'Oriel'].sublist(0, players),
    mission: MissionRun(this, hardness),
  );
}

/// A mission as it is played.
class MissionRun {
  const MissionRun(this.mission, this.hardness);

  MissionRun.fromJson(Map<String, dynamic> j)
    : this(
        Mission.values.byName(j['mission'] as String),
        Hardness.values.byName(j['hardness'] as String),
      );

  final Mission mission;
  final Hardness hardness;

  Goal get goal => mission.goalOn(hardness);
  int? get limit => mission.limitOn(hardness);

  bool isWon(PlayerView view) =>
      goal.isReached(view) || view.winner == view.player;

  /// Whether the time is over.
  bool isLate(PlayerView view) => limit != null && view.round > limit!;
  bool isLost(PlayerView view) =>
      !isWon(view) && (goal.isLost(view) || isLate(view));

  /// The goal and each bonus, as they stand.
  List<bool> tasks(PlayerView view) => [
    isWon(view),
    for (final b in mission.bonuses) b.isDone(view),
  ];

  Map<String, dynamic> toJson() => {
    'mission': mission.name,
    'hardness': hardness.name,
  };
}
