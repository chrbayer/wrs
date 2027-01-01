import 'package:turn_frame_app/turn_frame_app.dart';
import 'package:wrs_core/wrs_core.dart';
import 'package:wrs_protocol/wrs_protocol.dart' show SeatKind;

import '../online/online_session.dart';
import 'campaign.dart';
import 'game_session.dart';
import 'training.dart';

/// How a game ended for the player of this device.
class Outcome {
  const Outcome({
    required this.at,
    required this.rules,
    required this.size,
    required this.won,
    required this.rounds,
    required this.rivals,
    required this.deeds,
  });

  Outcome.fromJson(Map<String, dynamic> j)
    : at = DateTime.fromMillisecondsSinceEpoch(j['at'] as int),
      rules = RuleSet.values.byName(j['rules'] as String),
      size = GalaxySize.values.byName(j['size'] as String),
      won = j['won'] as bool,
      rounds = j['rounds'] as int,
      rivals = [
        for (final r in j['rivals'] as List) Rival.values.byName(r as String),
      ],
      deeds = Deeds.fromJson(j['deeds'] as List);

  /// With an id for the game. Null for those that do not count: unfinished
  /// ones, exercises, missions, and those of several people at one device.
  static (String, Outcome)? of(GameSession session) {
    if (!session.isOver) return null;
    final String id;
    final List<Rival> rivals;
    final me = session.view.player;
    switch (session) {
      case final LocalSession s:
        if (s.goal != null ||
            s.seats.where((seat) => seat == Seat.human).length > 1) {
          return null;
        }
        id = s.id;
        rivals = [
          for (final (p, seat) in s.seats.indexed)
            if (p != me) Rival.values.byName(seat.name),
        ];
      case final OnlineSession s:
        // Enough to tell games apart, but not to play in them.
        id = 'online-${s.ticket.substring(0, 8)}';
        rivals = [
          for (final (p, seat) in s.info.seats.indexed)
            if (p != me)
              // Nobody is told which kind of computer it was.
              seat.kind == SeatKind.human ? Rival.human : Rival.computer,
        ];
      case _:
        return null;
    }
    final view = session.view;
    return (
      id,
      Outcome(
        at: DateTime.now(),
        rules: view.config.rules,
        size: view.config.size,
        won: view.winner == me,
        rounds: view.round,
        rivals: rivals,
        deeds: view.deeds,
      ),
    );
  }

  final DateTime at;
  final RuleSet rules;
  final GalaxySize size;
  final bool won;
  final int rounds;
  final List<Rival> rivals;
  final Deeds deeds;

  Map<String, dynamic> toJson() => {
    'at': at.millisecondsSinceEpoch,
    'rules': rules.name,
    'size': size.name,
    'won': won,
    'rounds': rounds,
    'rivals': [for (final r in rivals) r.name],
    'deeds': deeds.toJson(),
  };
}

/// Against whom a game was played. The names are stored.
enum Rival {
  balanced,
  rush,
  fortress,
  economy,

  /// Any kind, in an online game.
  computer,
  human;

  bool get isCharacter => index < computer.index;
}

/// The awards. Worked out from what is stored, so they are not stored
/// themselves.
enum Medal {
  firstStar,
  firstWin,
  tenWins(10),
  hundredStars(100),
  quickWin,
  unbeaten,
  threeRivals,
  largeGalaxy,
  allRules(2),
  allCharacters(4),
  humanWin,

  // Only with the standard rules.
  fortress,
  calm,
  partners,

  basicTraining(5),
  allTraining(9),

  campaign(7),
  campaignExtras(14);

  const Medal([this.goal = 1]);
  final int goal;

  bool get isForTraining =>
      index >= basicTraining.index && index < campaign.index;
  bool get isForCampaign => index >= campaign.index;
  bool get isForStandard =>
      index >= fortress.index && index < basicTraining.index;

  /// Most games for two take longer.
  static const quickRounds = 25;

  /// How much of [goal] is reached, or more.
  int progress(
    Iterable<Outcome> games,
    Set<Exercise> exercises,
    Map<Mission, MissionResult> missions,
  ) {
    final wins = games.where((g) => g.won);
    int once(bool Function(Outcome) test) => wins.any(test) ? 1 : 0;
    int sum(int Function(Deeds) what) =>
        games.fold(0, (sum, g) => sum + what(g.deeds));
    return switch (this) {
      firstStar || hundredStars => sum((d) => d.taken),
      firstWin || tenWins => wins.length,
      quickWin => once((g) => g.rounds <= quickRounds),
      unbeaten => once((g) => g.deeds.lost == 0),
      threeRivals => once((g) => g.rivals.length == 3),
      largeGalaxy => once((g) => g.size == GalaxySize.large),
      allRules => {for (final g in wins) g.rules}.length,
      allCharacters => {
        for (final g in wins) ...g.rivals.where((r) => r.isCharacter),
      }.length,
      humanWin => once((g) => g.rivals.contains(Rival.human)),
      fortress => sum((d) => d.fortresses),
      calm => sum((d) => d.calmed),
      partners => sum((d) => d.together),
      basicTraining => exercises.where((e) => e.rules.isBasic).length,
      allTraining => exercises.length,
      campaign => missions.length,
      campaignExtras => missions.values.fold(
        0,
        (sum, m) => sum + m.bonuses.length,
      ),
    };
  }
}

/// What was ever reached in a mission that was won.
class MissionResult {
  const MissionResult(this.hardness, this.bonuses);

  /// The hardest one it was won on.
  final Hardness hardness;

  /// Places in [Mission.bonuses].
  final Set<int> bonuses;
}

/// Everything the player has achieved on this device.
class Career {
  Career(TextStorage storage)
    : _games = Records(
        storage,
        'career.',
        isValid: (e) {
          Outcome.fromJson(e);
          return true;
        },
      ),
      _exercises = Records(storage, 'training.', isValid: (_) => true),
      _missions = Records(storage, 'mission.', isValid: (_) => true);

  final Records _games, _exercises;

  /// One for each thing reached, as they never change: `brigg.hard` for the
  /// level and `brigg.1` for the second bonus.
  final Records _missions;

  late final List<BackupPart> backupParts = [
    _games.backupPart('career'),
    _exercises.backupPart('training'),
    _missions.backupPart('missions'),
  ];

  Future<Set<Exercise>> exercises() async {
    final names = (await _exercises.all()).keys.toSet();
    return {
      for (final e in Exercise.values)
        if (names.contains(e.name)) e,
    };
  }

  /// Those that were won.
  Future<Map<Mission, MissionResult>> missions() async {
    final names = (await _missions.all()).keys.toSet();
    return {
      for (final m in Mission.values)
        if (Hardness.values
                .where((h) => names.contains('${m.name}.${h.name}'))
                .lastOrNull
            case final hardness?)
          m: MissionResult(hardness, {
            for (var i = 0; i < m.bonuses.length; i++)
              if (names.contains('${m.name}.$i')) i,
          }),
    };
  }

  /// All finished games that count.
  Future<List<Outcome>> outcomes() async => [
    for (final game in (await _games.all()).values) Outcome.fromJson(game),
  ];

  /// How far each medal is.
  Future<Map<Medal, int>> medals() async {
    final games = await outcomes();
    final done = await exercises();
    final won = await missions();
    return {for (final m in Medal.values) m: m.progress(games, done, won)};
  }

  /// Notes how a game or an exercise ended, and returns the medals it brought.
  /// Nothing happens if it is known or does not count.
  Future<List<Medal>> note(GameSession session) async {
    final before = await medals();
    if (session case LocalSession(:final training?)) {
      if (!session.isWon) return const [];
      await _exercises.add(training.exercise.name, {
        'at': DateTime.now().millisecondsSinceEpoch,
      });
    } else if (session case LocalSession(:final mission?)) {
      if (!session.isWon) return const [];
      final name = mission.mission.name;
      final now = {'at': DateTime.now().millisecondsSinceEpoch};
      await _missions.add('$name.${mission.hardness.name}', now);
      for (final (i, bonus) in mission.mission.bonuses.indexed) {
        if (bonus.isDone(session.view)) await _missions.add('$name.$i', now);
      }
    } else if (Outcome.of(session) case (final id, final outcome)?) {
      await _games.add(id, outcome.toJson());
    }
    final after = await medals();
    return [
      for (final m in Medal.values)
        if (before[m]! < m.goal && after[m]! >= m.goal) m,
    ];
  }
}
