import 'engine.dart';
import 'rng.dart';
import 'rules.dart';
import 'state.dart';

typedef _Place = ({int x, int y});

/// Creates the map and the first round. A map that is too crowded gets fewer
/// stars than asked for.
GameState newGame(GameConfig config) {
  final players = config.players;
  if (players < Rules.minPlayers || players > Rules.maxPlayers) {
    throw ArgumentError.value(players, 'players');
  }
  final rng = Rng(config.seed);
  final places = _places(config.size.stars(players), rng);
  final homes = _homes(places, players);
  // The places are equally far apart but not equally good.
  rng.shuffle(homes);
  final rates = [
    for (var i = 0; i < places.length; i++)
      homes.contains(i)
          ? Rules.homeRate
          : 1 + rng.nextInt(Rules.maxNaturalRate),
  ];
  final startShips = _startShips(places, homes, rates);
  final names = _names(places.length, rng);
  final stars = [
    for (final (i, place) in places.indexed)
      Star(
        id: i,
        name: names[i],
        x: place.x,
        y: place.y,
        rate: rates[i],
        owner: homes.contains(i) ? homes.indexOf(i) : null,
        home: homes.contains(i),
        force: Force(
          fighters: homes.contains(i)
              ? startShips[homes.indexOf(i)]
              : rates[i] * Rules.neutralShipsLow +
                    rng.nextInt(
                      rates[i] *
                              (Rules.neutralShipsHigh - Rules.neutralShipsLow) +
                          1,
                    ),
        ),
      ),
  ];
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
  );
}

int _distanceSquared(_Place a, _Place b) {
  final dx = a.x - b.x, dy = a.y - b.y;
  return dx * dx + dy * dy;
}

bool _near(_Place a, _Place b) =>
    _distanceSquared(a, b) <= Rules.sight * Rules.sight;

/// Every star has a neighbour in sight, so all can be reached step by step.
List<_Place> _places(int count, Rng rng) {
  final places = <_Place>[];
  for (var i = 0; i < count; i++) {
    for (var attempt = 0; attempt < Rules.placementAttempts; attempt++) {
      final place = (
        x: rng.nextInt(Rules.mapWidth + 1),
        y: rng.nextInt(Rules.mapHeight + 1),
      );
      final free = places.every(
        (p) =>
            _distanceSquared(p, place) >=
            Rules.minStarDistance * Rules.minStarDistance,
      );
      if (free && (places.isEmpty || places.any((p) => _near(p, place)))) {
        places.add(place);
        break;
      }
    }
  }
  return places;
}

/// The places with the largest possible distance between the closest two, so
/// nobody starts surrounded. Tries all combinations.
List<int> _homes(List<_Place> places, int players) {
  var best = <int>[];
  var bestDistance = -1;
  void choose(List<int> chosen, int closest) {
    if (chosen.length == players) {
      best = [...chosen];
      bestDistance = closest;
      return;
    }
    for (var i = chosen.isEmpty ? 0 : chosen.last + 1; i < places.length; i++) {
      var distance = closest;
      for (final c in chosen) {
        final d = _distanceSquared(places[c], places[i]);
        if (d < distance) distance = d;
      }
      if (distance > bestDistance) choose([...chosen, i], distance);
    }
  }

  choose([], 1 << 30);
  return best;
}

/// Whoever has less around them gets more ships. The sum stays the same.
List<int> _startShips(List<_Place> places, List<int> homes, List<int> rates) {
  // Neighbours count fully and their neighbours half, so all is doubled.
  final scores = <int>[];
  for (final home in homes) {
    final direct = [
      for (var i = 0; i < places.length; i++)
        if (!homes.contains(i) && _near(places[home], places[i])) i,
    ];
    final second = [
      for (var i = 0; i < places.length; i++)
        if (!homes.contains(i) &&
            !direct.contains(i) &&
            direct.any((d) => _near(places[d], places[i])))
          i,
    ];
    final score =
        direct.fold<int>(0, (sum, i) => sum + 2 * rates[i]) +
        second.fold<int>(0, (sum, i) => sum + rates[i]);
    scores.add(score < 2 ? 2 : score);
  }
  final pool = Rules.startShips * homes.length;
  final inverse = scores.fold(0.0, (sum, s) => sum + 1 / s);
  final ships = [
    for (final s in scores)
      (pool / s / inverse).round().clamp(
        Rules.minStartShips,
        Rules.maxStartShips,
      ),
  ];
  // Rounding and limits have moved the sum.
  var rest = pool - ships.fold<int>(0, (sum, s) => sum + s);
  while (rest != 0) {
    var index = 0;
    for (var i = 1; i < ships.length; i++) {
      if (rest > 0 ? ships[i] < ships[index] : ships[i] > ships[index]) {
        index = i;
      }
    }
    ships[index] += rest.sign;
    rest -= rest.sign;
  }
  return ships;
}

const _prefixes = [
  'Alpha', 'Beta', 'Gamma', 'Delta', 'Epsilon', 'Zeta', //
  'Nova', 'Proxima', 'Sirius', 'Vega', 'Rigel', 'Altair',
];
const _suffixes = ['Prime', 'Major', 'Minor', 'I', 'II', 'III', 'IV', 'V'];

/// Every name is given once.
List<String> _names(int count, Rng rng) {
  final long = [
    for (final p in _prefixes)
      for (final s in _suffixes) '$p $s',
  ];
  final short = [..._prefixes];
  rng
    ..shuffle(long)
    ..shuffle(short);
  return [
    for (var i = 0; i < count; i++)
      short.isNotEmpty && rng.chance(50)
          ? short.removeLast()
          : long.removeLast(),
  ];
}
