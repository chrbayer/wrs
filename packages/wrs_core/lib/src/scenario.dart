import 'engine.dart';
import 'pact.dart';
import 'rng.dart';
import 'state.dart';

/// A star of a map that somebody has drawn.
class StartStar {
  const StartStar(
    this.name,
    this.x,
    this.y, {
    required this.rate,
    required this.ships,
    this.owner,
    this.batteries = 0,
    this.home = false,
  });

  final String name;
  final int x, y, rate, ships;
  final int? owner;
  final int batteries;
  final bool home;
}

/// Begins on a map that is always the same. Only the luck in battle depends on
/// the seed. Unlike in other games, there may be a single player. The first
/// player has been told who owns the stars in [known], which may be out of
/// date, and some may begin with [pacts].
GameState startOn(
  GameConfig config,
  List<StartStar> map, {
  Map<int, int?> known = const {},
  List<Pact> pacts = const [],
}) {
  final stars = [
    for (final (i, s) in map.indexed)
      Star(
        id: i,
        name: s.name,
        x: s.x,
        y: s.y,
        rate: s.rate,
        owner: s.owner,
        home: s.home,
        batteries: s.batteries,
        force: Force(fighters: s.ships),
      ),
  ];
  final state = firstRound(config, stars, Rng(config.seed), pacts: pacts);
  for (final MapEntry(key: id, value: owner) in known.entries) {
    final star = stars[id];
    if (star.owner == 0) continue;
    state.memory.first[id] ??= Sighting(
      owner: owner,
      rate: star.rate,
      seen: 1,
      batteries: owner == star.owner ? star.batteries : 0,
    );
  }
  return state;
}

/// The first round with these [stars], as each player knows them.
GameState firstRound(
  GameConfig config,
  List<Star> stars,
  Rng rng, {
  List<Pact> pacts = const [],
}) {
  final players = config.players;
  final memory = [for (var p = 0; p < players; p++) <int, Sighting>{}];
  for (final (player, known) in memory.indexed) {
    look(stars, {player}, player, 1, known);
  }
  return GameState(
    config: config,
    round: 1,
    stars: stars,
    fleets: const [],
    memory: memory,
    alive: List.filled(players, true),
    history: [tally(stars, const [], players)],
    rng: rng,
    deeds: List.filled(players, const Deeds()),
    pacts: pacts,
  );
}
