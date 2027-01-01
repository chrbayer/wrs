import 'pact.dart';
import 'rng.dart';
import 'rules.dart';

/// What a game is set up with. The same settings always give the same map.
class GameConfig {
  const GameConfig({
    required this.seed,
    this.players = 2,
    this.size = GalaxySize.medium,
    this.victory = Victory.conquest,
    this.fog = true,
    this.balance = Balance.standard,
    bool uprisings = true,
    bool pacts = true,
    this.rules = RuleSet.standard,
  }) : uprisings = uprisings && rules != RuleSet.basic,
       pacts = pacts && rules != RuleSet.basic;

  GameConfig.fromJson(Map<String, dynamic> j)
    : this(
        seed: j['seed'] as int,
        players: j['players'] as int,
        size: GalaxySize.values.byName(j['size'] as String),
        victory: Victory.values.byName(j['victory'] as String),
        fog: j['fog'] as bool,
        balance: Balance.values.byName(j['balance'] as String),
        uprisings: j['uprisings'] as bool,
        pacts: j['pacts'] as bool,
        // Missing in version 4.
        rules: RuleSet.values.byName(j['rules'] as String? ?? 'standard'),
      );

  final int seed;
  final int players;
  final GalaxySize size;
  final Victory victory;
  final bool fog;
  final Balance balance;

  /// Never with the basic rules.
  final bool uprisings, pacts;
  final RuleSet rules;

  Map<String, dynamic> toJson() => {
    'seed': seed,
    'players': players,
    'size': size.name,
    'victory': victory.name,
    'fog': fog,
    'balance': balance.name,
    'uprisings': uprisings,
    'pacts': pacts,
    'rules': rules.name,
  };
}

/// A number of ships. Further kinds of ships become further fields here.
class Force {
  const Force({this.fighters = 0, this.bombers = 0});

  Force.fromJson(Map<String, dynamic> j)
    : fighters = j['fighters'] as int,
      bombers = j['bombers'] as int;

  static const none = Force();

  final int fighters, bombers;

  int get total => fighters + bombers;
  bool get isEmpty => total == 0;

  /// The slowest ship decides.
  int get speed => bombers > 0 ? Rules.bomberSpeed : Rules.fighterSpeed;

  /// Shots per round of battle. [morale] in percent, only for fighters.
  int attack([int morale = 100]) =>
      (fighters * morale + bombers * Rules.bomberAttack) ~/ 100;

  /// The same as defender, who shoots better by [percent].
  int defense(int percent) =>
      (fighters * 100 + bombers * Rules.bomberDefense) * percent ~/ 10000;

  /// Whether a part of the force can be taken away.
  bool contains(Force other) =>
      other.fighters >= 0 &&
      other.fighters <= fighters &&
      other.bombers >= 0 &&
      other.bombers <= bombers;

  Force operator +(Force other) => Force(
    fighters: fighters + other.fighters,
    bombers: bombers + other.bombers,
  );
  Force operator -(Force other) => Force(
    fighters: fighters - other.fighters,
    bombers: bombers - other.bombers,
  );

  @override
  bool operator ==(Object other) =>
      other is Force && other.fighters == fighters && other.bombers == bombers;
  @override
  int get hashCode => Object.hash(fighters, bombers);
  @override
  String toString() => 'Force($fighters, $bombers)';

  Map<String, dynamic> toJson() => {'fighters': fighters, 'bombers': bombers};
}

/// What a star works on.
enum Production {
  fighters,
  bombers,
  upgrade,
  battery;

  bool isIn(RuleSet rules) =>
      !rules.isBasic || this == fighters || this == upgrade;
}

/// The ships of a star go to another own one in every round, all but [keep]
/// fighters.
class Transfer {
  const Transfer(this.to, {this.keep = 0});

  Transfer.fromJson(Map<String, dynamic> j)
    : to = j['to'] as int,
      keep = j['keep'] as int;

  final int to, keep;

  Map<String, dynamic> toJson() => {'to': to, 'keep': keep};
}

class Star {
  const Star({
    required this.id,
    required this.name,
    required this.x,
    required this.y,
    required this.rate,
    required this.force,
    this.owner,
    this.batteries = 0,
    this.production = Production.fighters,
    this.progress = 0,
    this.home = false,
    this.calmUntil = 0,
    this.transfer,
  });

  Star.fromJson(Map<String, dynamic> j)
    : id = j['id'] as int,
      name = j['name'] as String,
      x = j['x'] as int,
      y = j['y'] as int,
      rate = j['rate'] as int,
      force = Force.fromJson(j['force'] as Map<String, dynamic>),
      owner = j['owner'] as int?,
      batteries = j['batteries'] as int,
      production = Production.values.byName(j['production'] as String),
      progress = j['progress'] as int,
      home = j['home'] as bool,
      calmUntil = j['calmUntil'] as int,
      transfer = switch (j['transfer']) {
        final Map<String, dynamic> t => Transfer.fromJson(t),
        _ => null,
      };

  /// Also the place in the list of stars.
  final int id;
  final String name;
  final int x, y;

  /// Ships per round.
  final int rate;
  final Force force;

  /// Null for a neutral star.
  final int? owner;
  final int batteries;
  final Production production;

  /// Rounds spent on the upgrade or the next bombers so far, or ships spent on
  /// the next battery.
  final int progress;

  /// Somebody started here. Such a star never rises against anybody.
  final bool home;

  /// The first round in which there may be another uprising.
  final int calmUntil;

  final Transfer? transfer;

  /// The same star without an owner.
  Star freed(Force force) => Star(
    id: id,
    name: name,
    x: x,
    y: y,
    rate: rate,
    force: force,
    batteries: batteries ~/ 2,
    home: home,
    calmUntil: calmUntil,
  );

  Star copyWith({
    int? rate,
    Force? force,
    int? owner,
    int? batteries,
    Production? production,
    int? progress,
    int? calmUntil,
    Transfer? Function()? transfer,
  }) => Star(
    id: id,
    name: name,
    x: x,
    y: y,
    rate: rate ?? this.rate,
    force: force ?? this.force,
    owner: owner ?? this.owner,
    batteries: batteries ?? this.batteries,
    production: production ?? this.production,
    progress: progress ?? this.progress,
    home: home,
    calmUntil: calmUntil ?? this.calmUntil,
    transfer: transfer == null ? this.transfer : transfer(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'x': x,
    'y': y,
    'rate': rate,
    'force': force.toJson(),
    'owner': owner,
    'batteries': batteries,
    'production': production.name,
    'progress': progress,
    'home': home,
    'calmUntil': calmUntil,
    'transfer': transfer?.toJson(),
  };
}

/// Ships on their way. They cannot be called back.
class Fleet {
  const Fleet({
    required this.owner,
    required this.from,
    required this.to,
    required this.force,
    required this.departed,
    required this.arrives,
  });

  Fleet.fromJson(Map<String, dynamic> j)
    : owner = j['owner'] as int,
      from = j['from'] as int,
      to = j['to'] as int,
      force = Force.fromJson(j['force'] as Map<String, dynamic>),
      departed = j['departed'] as int,
      arrives = j['arrives'] as int;

  final int owner;
  final int from, to;
  final Force force;

  /// Rounds in which the fleet left and will be there.
  final int departed, arrives;

  /// Where the fleet is in [round], with the stars it flies between.
  ({int x, int y}) placeIn(int round, Star from, Star to) {
    final done = round - departed, whole = arrives - departed;
    return (
      x: from.x + (to.x - from.x) * done ~/ whole,
      y: from.y + (to.y - from.y) * done ~/ whole,
    );
  }

  Map<String, dynamic> toJson() => {
    'owner': owner,
    'from': from,
    'to': to,
    'force': force.toJson(),
    'departed': departed,
    'arrives': arrives,
  };
}

/// What a player remembers of a star of somebody else.
class Sighting {
  const Sighting({
    required this.owner,
    required this.rate,
    required this.seen,
    required this.batteries,
    this.force,
    this.counted,
  });

  Sighting.fromJson(Map<String, dynamic> j)
    : owner = j['owner'] as int?,
      rate = j['rate'] as int,
      seen = j['seen'] as int,
      // Null in older games if only their presence was known.
      batteries = j['batteries'] as int? ?? 1,
      force = j['force'] == null
          ? null
          : Force.fromJson(j['force'] as Map<String, dynamic>),
      counted = j['counted'] as int?;

  final int? owner;
  final int rate;

  /// The last round in which the star was in sight.
  final int seen;

  final int batteries;

  /// Ships there after the last battle the player took part in, and the round
  /// of that battle. Null if they are unknown.
  final Force? force;
  final int? counted;

  Map<String, dynamic> toJson() => {
    'owner': owner,
    'rate': rate,
    'seen': seen,
    'batteries': batteries,
    'force': force?.toJson(),
    'counted': counted,
  };
}

/// The size of one player at the beginning of a round, for statistics.
class Tally {
  const Tally(this.stars, this.ships, this.rate);

  Tally.fromJson(List<dynamic> j)
    : stars = j[0] as int,
      ships = j[1] as int,
      rate = j[2] as int;

  final int stars, ships, rate;

  List<int> toJson() => [stars, ships, rate];
}

/// What a player has done since the beginning.
class Deeds {
  const Deeds({
    this.taken = 0,
    this.lost = 0,
    this.fortresses = 0,
    this.calmed = 0,
    this.together = 0,
    this.attacksWon = 0,
    this.attacksLost = 0,
    this.defencesWon = 0,
    this.defencesLost = 0,
    this.built = 0,
    this.shipsLost = 0,
    this.destroyed = 0,
  });

  factory Deeds.fromJson(List<dynamic> j) {
    // Whatever was not counted yet is missing at the end.
    int at(int i) => i < j.length ? j[i] as int : 0;
    return Deeds(
      taken: at(0),
      lost: at(1),
      fortresses: at(2),
      calmed: at(3),
      together: at(4),
      attacksWon: at(5),
      attacksLost: at(6),
      defencesWon: at(7),
      defencesLost: at(8),
      built: at(9),
      shipsLost: at(10),
      destroyed: at(11),
    );
  }

  /// Stars from anybody, or to anybody, each as often as it happened.
  final int taken, lost;

  /// Taken with as many batteries as possible.
  final int fortresses;

  /// Uprisings put down.
  final int calmed;

  /// Taken by an attack with the partner, whoever got the star.
  final int together;

  /// Battles. Those with a partner count for both.
  final int attacksWon, attacksLost, defencesWon, defencesLost;

  /// Ships, in battles and uprisings.
  final int built, shipsLost, destroyed;

  Deeds operator +(Deeds o) => Deeds(
    taken: taken + o.taken,
    lost: lost + o.lost,
    fortresses: fortresses + o.fortresses,
    calmed: calmed + o.calmed,
    together: together + o.together,
    attacksWon: attacksWon + o.attacksWon,
    attacksLost: attacksLost + o.attacksLost,
    defencesWon: defencesWon + o.defencesWon,
    defencesLost: defencesLost + o.defencesLost,
    built: built + o.built,
    shipsLost: shipsLost + o.shipsLost,
    destroyed: destroyed + o.destroyed,
  );

  List<int> toJson() => [
    taken,
    lost,
    fortresses,
    calmed,
    together,
    attacksWon,
    attacksLost,
    defencesWon,
    defencesLost,
    built,
    shipsLost,
    destroyed,
  ];
}

/// Everything about a game. Never shown to a player, see `viewFor`.
class GameState {
  const GameState({
    required this.config,
    required this.round,
    required this.stars,
    required this.fleets,
    required this.memory,
    required this.alive,
    required this.history,
    required this.rng,
    required this.deeds,
    this.pacts = const [],
    this.offers = const [],
    this.winner,
  });

  factory GameState.fromJson(Map<String, dynamic> j) {
    if (!const [4, version].contains(j['version'])) {
      throw FormatException('Unknown version ${j['version']}');
    }
    return GameState(
      config: GameConfig.fromJson(j['config'] as Map<String, dynamic>),
      round: j['round'] as int,
      stars: [
        for (final s in j['stars'] as List)
          Star.fromJson(s as Map<String, dynamic>),
      ],
      fleets: [
        for (final f in j['fleets'] as List)
          Fleet.fromJson(f as Map<String, dynamic>),
      ],
      memory: [
        for (final m in j['memory'] as List)
          {
            for (final MapEntry(:key, :value)
                in (m as Map<String, dynamic>).entries)
              int.parse(key): Sighting.fromJson(value as Map<String, dynamic>),
          },
      ],
      alive: (j['alive'] as List).cast<bool>(),
      history: [
        for (final round in j['history'] as List)
          [for (final t in round as List) Tally.fromJson(t as List)],
      ],
      rng: Rng.fromJson(j['rng'] as List),
      deeds: [
        // Not counted in version 4.
        for (final d
            in j['deeds'] as List? ??
                List.filled(
                  (j['alive'] as List).length,
                  const Deeds().toJson(),
                ))
          Deeds.fromJson(d as List),
      ],
      pacts: [
        for (final p in j['pacts'] as List)
          Pact.fromJson(p as Map<String, dynamic>),
      ],
      offers: [
        for (final o in j['offers'] as List)
          Offer.fromJson(o as Map<String, dynamic>),
      ],
      winner: j['winner'] as int?,
    );
  }

  /// Of the saved form.
  static const version = 5;

  final GameConfig config;

  /// Counts from 1.
  final int round;
  final List<Star> stars;
  final List<Fleet> fleets;

  /// Per player: other stars they have seen, by number.
  final List<Map<int, Sighting>> memory;
  final List<bool> alive;

  /// Per round and player.
  final List<List<Tally>> history;

  /// Must be cloned before it is used.
  final Rng rng;

  /// Per player.
  final List<Deeds> deeds;
  final List<Pact> pacts;
  final List<Offer> offers;
  final int? winner;

  Pact? pactOf(int player) =>
      pacts.where((p) => p.partnerOf(player) != null).firstOrNull;

  int get players => config.players;

  int get totalRate => stars.fold(0, (sum, s) => sum + s.rate);

  int rateOf(int player) =>
      stars.fold(0, (sum, s) => s.owner == player ? sum + s.rate : sum);

  Map<String, dynamic> toJson() => {
    'version': version,
    'config': config.toJson(),
    'round': round,
    'stars': [for (final s in stars) s.toJson()],
    'fleets': [for (final f in fleets) f.toJson()],
    'memory': [
      // Sorted, as JavaScript orders such keys on its own.
      for (final m in memory)
        {for (final id in m.keys.toList()..sort()) '$id': m[id]!.toJson()},
    ],
    'alive': alive,
    'history': [
      for (final round in history) [for (final t in round) t.toJson()],
    ],
    'rng': rng.toJson(),
    'deeds': [for (final d in deeds) d.toJson()],
    'pacts': [for (final p in pacts) p.toJson()],
    'offers': [for (final o in offers) o.toJson()],
    'winner': winner,
  };
}
