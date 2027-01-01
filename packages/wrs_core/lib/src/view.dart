import 'command.dart';
import 'pact.dart';
import 'rules.dart';
import 'state.dart';
import 'uprising.dart';

/// A star as one player knows it.
class StarView {
  const StarView({
    required this.id,
    required this.name,
    required this.x,
    required this.y,
    required this.owner,
    required this.rate,
    required this.inSight,
    this.batteries = 0,
    this.force,
    this.counted,
    this.production,
    this.progress = 0,
    this.unrest = 0,
    this.transfer,
  });

  StarView.fromJson(Map<String, dynamic> j)
    : id = j['id'] as int,
      name = j['name'] as String,
      x = j['x'] as int,
      y = j['y'] as int,
      owner = j['owner'] as int?,
      rate = j['rate'] as int,
      inSight = j['inSight'] as bool,
      batteries = j['batteries'] as int,
      force = j['force'] == null
          ? null
          : Force.fromJson(j['force'] as Map<String, dynamic>),
      counted = j['counted'] as int?,
      production = j['production'] == null
          ? null
          : Production.values.byName(j['production'] as String),
      progress = j['progress'] as int,
      unrest = j['unrest'] as int,
      transfer = switch (j['transfer']) {
        final Map<String, dynamic> t => Transfer.fromJson(t),
        _ => null,
      };

  final int id;
  final String name;
  final int x, y;
  final int? owner;
  final int rate;

  /// Whether owner and rate are up to date.
  final bool inSight;

  final int batteries;

  /// Null if unknown.
  final Force? force;

  /// The round [force] was counted in, or null if it is right now.
  final int? counted;

  /// Only for own stars.
  final Production? production;
  final int progress;

  /// The chance of an uprising in this round, in thousandths.
  final int unrest;

  /// Only known of own stars.
  final Transfer? transfer;

  int distanceSquared(StarView other) {
    final dx = x - other.x, dy = y - other.y;
    return dx * dx + dy * dy;
  }

  /// Rounds on the way to [other], for fighters unless [force] is given.
  int travelTo(StarView other, [Force force = Force.none]) =>
      travelTime(x - other.x, y - other.y, force.speed);

  StarView _planned({
    Force? force,
    Production? production,
    int? progress,
    Transfer? Function()? transfer,
  }) => StarView(
    id: id,
    name: name,
    x: x,
    y: y,
    owner: owner,
    rate: rate,
    inSight: inSight,
    batteries: batteries,
    force: force ?? this.force,
    counted: counted,
    production: production ?? this.production,
    progress: progress ?? this.progress,
    unrest: unrest,
    transfer: transfer == null ? this.transfer : transfer(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'x': x,
    'y': y,
    'owner': owner,
    'rate': rate,
    'inSight': inSight,
    'batteries': batteries,
    'force': force?.toJson(),
    'counted': counted,
    'production': production?.name,
    'progress': progress,
    'unrest': unrest,
    'transfer': transfer?.toJson(),
  };
}

/// A fleet of somebody else on the radar. Nobody knows where it comes from or
/// goes to.
class Blip {
  const Blip({
    required this.owner,
    required this.size,
    required this.x,
    required this.y,
    this.before,
  });

  Blip.fromJson(Map<String, dynamic> j)
    : owner = j['owner'] as int,
      size = BlipSize.values.byName(j['size'] as String),
      x = j['x'] as int,
      y = j['y'] as int,
      before = switch (j['before']) {
        [final int x, final int y] => (x: x, y: y),
        _ => null,
      };

  final int owner;
  final BlipSize size;
  final int x, y;

  /// Where it was a round ago, if that was in reach of the radar as well.
  final ({int x, int y})? before;

  Map<String, dynamic> toJson() => {
    'owner': owner,
    'size': size.name,
    'x': x,
    'y': y,
    'before': switch (before) {
      (:final x, :final y) => [x, y],
      null => null,
    },
  };
}

/// How the game went, for whoever is done with it: after the end for all
/// players, and before that only for the one who is out.
class Review {
  const Review(this.history, this.deeds);

  Review.fromJson(Map<String, dynamic> j)
    : history = {
        for (final h in j['history'] as List)
          (h as List)[0] as int: [
            for (final t in h[1] as List) Tally.fromJson(t as List),
          ],
      },
      deeds = {
        for (final d in j['deeds'] as List)
          (d as List)[0] as int: Deeds.fromJson(d[1] as List),
      };

  /// By player and round.
  final Map<int, List<Tally>> history;
  final Map<int, Deeds> deeds;

  Map<String, dynamic> toJson() => {
    'history': [
      for (final MapEntry(:key, :value) in history.entries)
        [
          key,
          [for (final t in value) t.toJson()],
        ],
    ],
    'deeds': [
      for (final MapEntry(:key, :value) in deeds.entries) [key, value.toJson()],
    ],
  };
}

Review? _reviewOf(GameState state, int player) {
  final over = state.winner != null;
  if (!over && state.alive[player]) return null;
  final shown = [
    for (var p = 0; p < state.players; p++)
      if (over || p == player) p,
  ];
  return Review(
    {
      for (final p in shown) p: [for (final round in state.history) round[p]],
    },
    {for (final p in shown) p: state.deeds[p]},
  );
}

/// Everything one player may know, and nothing else. The app and the computer
/// players work only with this.
class PlayerView {
  const PlayerView({
    required this.player,
    required this.config,
    required this.round,
    required this.stars,
    required this.fleets,
    required this.blips,
    required this.alive,
    required this.totalRate,
    required this.deeds,
    this.review,
    this.pact,
    this.offers = const [],
    this.winner,
  });

  PlayerView.fromJson(Map<String, dynamic> j)
    : player = j['player'] as int,
      config = ViewConfig.fromJson(j['config'] as Map<String, dynamic>),
      round = j['round'] as int,
      stars = {
        for (final s in j['stars'] as List)
          (s as Map<String, dynamic>)['id'] as int: StarView.fromJson(s),
      },
      fleets = [
        for (final f in j['fleets'] as List)
          Fleet.fromJson(f as Map<String, dynamic>),
      ],
      blips = [
        for (final b in j['blips'] as List)
          Blip.fromJson(b as Map<String, dynamic>),
      ],
      alive = (j['alive'] as List).cast<bool>(),
      totalRate = j['totalRate'] as int,
      deeds = Deeds.fromJson(j['deeds'] as List),
      review = switch (j['review']) {
        final Map<String, dynamic> r => Review.fromJson(r),
        _ => null,
      },
      pact = switch (j['pact']) {
        final Map<String, dynamic> p => Pact.fromJson(p),
        _ => null,
      },
      offers = [
        for (final o in j['offers'] as List)
          Offer.fromJson(o as Map<String, dynamic>),
      ],
      winner = j['winner'] as int?;

  final int player;

  /// Without the seed, from which the whole map could be worked out.
  final ViewConfig config;
  final int round;

  /// The stars the player has ever seen, by number.
  final Map<int, StarView> stars;

  /// Own fleets and those of a partner who shares their sight; without fog
  /// those of all.
  final List<Fleet> fleets;

  /// Fleets of others that a star has noticed.
  final List<Blip> blips;
  final List<bool> alive;

  /// Of the whole map. Known to everybody, as it decides about dominance.
  final int totalRate;

  /// Only the own ones.
  final Deeds deeds;

  /// Null while the player is in the game.
  final Review? review;

  /// Only the own one; what others agree on is their secret.
  final Pact? pact;

  /// From and to the player.
  final List<Offer> offers;
  final int? winner;

  int? get partner => pact?.partnerOf(player);

  /// Stars that show what is around them: the own ones, and those of a
  /// partner who shares their sight.
  Iterable<StarView> get lookouts => stars.values.where(
    (s) =>
        s.owner == player ||
        s.owner != null && s.owner == partner && pact!.shows(player),
  );

  Iterable<StarView> get ownStars =>
      stars.values.where((s) => s.owner == player);
  Iterable<Fleet> get ownFleets => fleets.where((f) => f.owner == player);

  int get ownRate => ownStars.fold(0, (sum, s) => sum + s.rate);

  int get ownShips =>
      ownStars.fold(0, (sum, s) => sum + s.force!.total) +
      ownFleets.fold(0, (sum, f) => sum + f.force.total);

  /// Why [command] is not possible now, or null. This is the only place that
  /// decides about it, for the app, the computer players and the engine.
  Violation? check(Command command) {
    if (winner != null || !alive[player]) return Violation.gameOver;
    switch (command) {
      case SendFleet(:final from, :final to, :final force):
        final source = stars[from];
        if (source == null || stars[to] == null) return Violation.unknownStar;
        if (source.owner != player) return Violation.notYourStar;
        if (from == to) return Violation.sameStar;
        if (force.isEmpty) return Violation.noShips;
        if (!source.force!.contains(force)) return Violation.notEnoughShips;
      case SetProduction(:final star, :final production):
        final own = stars[star];
        if (own == null) return Violation.unknownStar;
        if (own.owner != player) return Violation.notYourStar;
        if (!production.isIn(config.rules)) return Violation.notInRules;
        if (production == Production.upgrade && own.rate >= Rules.maxRate) {
          return Violation.fullyUpgraded;
        }
        if (production == Production.battery &&
            own.batteries >= Rules.maxBatteries) {
          return Violation.fullyFortified;
        }
      case SetTransfer(:final star, :final transfer):
        if (stars[star]?.owner != player) return Violation.notYourStar;
        if (transfer == null) return null;
        // Or a star could send more than it has.
        if (transfer.keep < 0) return Violation.notEnoughShips;
        if (transfer.to == star) return Violation.sameStar;
        if (stars[transfer.to]?.owner != player) return Violation.notYourStar;
      case OfferPact(:final to):
        if (!config.pacts ||
            to == player ||
            to < 0 ||
            to >= alive.length ||
            !alive[to] ||
            pact != null ||
            // It would never end.
            alive.where((a) => a).length < 3) {
          return Violation.noPact;
        }
      case RevokeOffer(:final other):
        if (!offers.any((o) => o.from == other || o.to == other)) {
          return Violation.noPact;
        }
      case EndPact():
        if (pact == null || pact!.ends != null) return Violation.noPact;
    }
    return null;
  }

  /// How things look once a possible [command] has been given.
  PlayerView after(Command command) {
    assert(check(command) == null);
    switch (command) {
      case SendFleet(:final from, :final to, :final force):
        final source = stars[from]!;
        return _with(
          source._planned(force: source.force! - force),
          Fleet(
            // A present belongs to the partner from the start.
            owner: stars[to]!.owner == partner ? partner ?? player : player,
            from: from,
            to: to,
            force: force,
            departed: round,
            arrives: round + source.travelTo(stars[to]!, force),
          ),
        );
      case SetProduction(:final star, :final production):
        final own = stars[star]!;
        if (own.production == production) return this;
        return _with(own._planned(production: production, progress: 0));
      case SetTransfer(:final star, :final transfer):
        return _with(stars[star]!._planned(transfer: () => transfer));
      case OfferPact(:final to, :final vision):
        return _talked(
          offers: [
            for (final o in offers)
              if (o.to != to) o,
            Offer(
              player,
              to,
              vision: vision,
              until: round + 1 + Rules.offerRounds,
            ),
          ],
        );
      case RevokeOffer(:final other):
        return _talked(
          offers: [
            for (final o in offers)
              if (o.from != other && o.to != other) o,
          ],
        );
      case EndPact():
        return _talked(
          pact: pact!.ending(round + 1 + Rules.noticeRounds, player),
        );
    }
  }

  /// What the transfers send at the end of the round, after all other
  /// commands. They pause while their target belongs to somebody else.
  List<SendFleet> get transfers => [
    for (final s in ownStars)
      if (s.transfer case final t? when stars[t.to]?.owner == player) ...[
        // Apart, as bombers would slow the fighters down.
        if (s.force!.fighters > t.keep)
          SendFleet(s.id, t.to, Force(fighters: s.force!.fighters - t.keep)),
        if (s.force!.bombers > 0)
          SendFleet(s.id, t.to, Force(bombers: s.force!.bombers)),
      ],
  ];

  PlayerView _with(StarView star, [Fleet? fleet]) => PlayerView(
    player: player,
    config: config,
    round: round,
    stars: {...stars, star.id: star},
    fleets: [...fleets, ?fleet],
    blips: blips,
    alive: alive,
    totalRate: totalRate,
    deeds: deeds,
    pact: pact,
    offers: offers,
    winner: winner,
  );

  PlayerView _talked({Pact? pact, List<Offer>? offers}) => PlayerView(
    player: player,
    config: config,
    round: round,
    stars: stars,
    fleets: fleets,
    blips: blips,
    alive: alive,
    totalRate: totalRate,
    deeds: deeds,
    review: review,
    pact: pact ?? this.pact,
    offers: offers ?? this.offers,
    winner: winner,
  );

  Map<String, dynamic> toJson() => {
    'player': player,
    'config': config.toJson(),
    'round': round,
    'stars': [for (final s in stars.values) s.toJson()],
    'fleets': [for (final f in fleets) f.toJson()],
    'blips': [for (final b in blips) b.toJson()],
    'alive': alive,
    'totalRate': totalRate,
    'deeds': deeds.toJson(),
    'review': ?review?.toJson(),
    'pact': pact?.toJson(),
    'offers': [for (final o in offers) o.toJson()],
    'winner': winner,
  };
}

/// The settings of a game that every player may know.
class ViewConfig {
  const ViewConfig(
    this.players,
    this.size,
    this.victory,
    this.fog,
    this.balance,
    bool uprisings,
    bool pacts, {
    required this.rules,
  }) : uprisings = uprisings && rules != RuleSet.basic,
       pacts = pacts && rules != RuleSet.basic;

  ViewConfig.of(GameConfig c)
    : this(
        c.players,
        c.size,
        c.victory,
        c.fog,
        c.balance,
        c.uprisings,
        c.pacts,
        rules: c.rules,
      );

  ViewConfig.fromJson(Map<String, dynamic> j)
    : this(
        j['players'] as int,
        GalaxySize.values.byName(j['size'] as String),
        Victory.values.byName(j['victory'] as String),
        j['fog'] as bool,
        Balance.values.byName(j['balance'] as String),
        j['uprisings'] as bool,
        j['pacts'] as bool,
        // Missing in games that began before there were several.
        rules: RuleSet.values.byName(j['rules'] as String? ?? 'standard'),
      );

  final int players;
  final GalaxySize size;
  final Victory victory;
  final bool fog;
  final Balance balance;

  /// Never with the basic rules.
  final bool uprisings, pacts;
  final RuleSet rules;

  /// For a new game with these settings.
  GameConfig withSeed(int seed) => GameConfig(
    seed: seed,
    players: players,
    size: size,
    victory: victory,
    fog: fog,
    balance: balance,
    uprisings: uprisings,
    pacts: pacts,
    rules: rules,
  );

  Map<String, dynamic> toJson() => {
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

/// What [player] knows at the beginning of the round.
PlayerView viewFor(GameState state, int player) {
  final open = !state.config.fog || state.winner != null;
  final pact = state.pactOf(player);
  final friends = friendsOf(player, pact);
  final stars = <int, StarView>{};
  final restless = state.config.uprisings && state.winner == null
      ? unrest(state.stars, state.fleets, state.alive, state.round, player)
      : const <int, int>{};
  for (final s in state.stars) {
    final own = s.owner == player;
    final known = state.memory[player][s.id];
    if (open || friends.contains(s.owner)) {
      stars[s.id] = StarView(
        id: s.id,
        name: s.name,
        x: s.x,
        y: s.y,
        owner: s.owner,
        rate: s.rate,
        inSight: true,
        batteries: s.batteries,
        force: s.force,
        production: own ? s.production : null,
        progress: own ? s.progress : 0,
        unrest: restless[s.id] ?? 0,
        transfer: own ? s.transfer : null,
      );
    } else if (known != null) {
      stars[s.id] = StarView(
        id: s.id,
        name: s.name,
        x: s.x,
        y: s.y,
        owner: known.owner,
        rate: known.rate,
        inSight: known.seen == state.round,
        batteries: known.batteries,
        force: known.force,
        counted: known.counted,
      );
    }
  }
  return PlayerView(
    player: player,
    config: ViewConfig.of(state.config),
    round: state.round,
    stars: stars,
    fleets: [
      for (final f in state.fleets)
        if (open || friends.contains(f.owner)) f,
    ],
    blips: open ? const [] : _blips(state, friends),
    alive: state.alive,
    totalRate: state.totalRate,
    deeds: state.deeds[player],
    review: _reviewOf(state, player),
    pact: pact,
    offers: [
      for (final o in state.offers)
        if (o.from == player || o.to == player) o,
    ],
    winner: state.winner,
  );
}

/// Whose stars and fleets [player] sees as if they were their own.
Set<int> friendsOf(int player, Pact? pact) => {
  player,
  if (pact != null && pact.shows(player)) pact.partnerOf(player)!,
};

/// Fleets that came close enough to a star of [friends] in the last round.
List<Blip> _blips(GameState state, Set<int> friends) {
  final own = [
    for (final s in state.stars)
      if (friends.contains(s.owner)) s,
  ];
  final blips = <Blip>[];
  for (final fleet in state.fleets) {
    if (friends.contains(fleet.owner)) continue;
    final from = state.stars[fleet.from], to = state.stars[fleet.to];
    final size = BlipSize.of(fleet.force.total);
    final before = fleet.placeIn(state.round - 1, from, to);
    final now = fleet.placeIn(state.round, from, to);
    if (!own.any((s) => _passes(s, before, now, size.range))) continue;
    blips.add(
      Blip(
        owner: fleet.owner,
        size: size,
        x: now.x,
        y: now.y,
        before: own.any((s) => _passes(s, before, before, size.range))
            ? before
            : null,
      ),
    );
  }
  // The order must not tell which fleet left first.
  return blips
    ..sort((a, b) => a.x != b.x ? a.x.compareTo(b.x) : a.y.compareTo(b.y));
}

/// Whether the way from [a] to [b] comes within [range] of a star. Only with
/// whole numbers.
bool _passes(Star star, ({int x, int y}) a, ({int x, int y}) b, int range) {
  final dx = b.x - a.x, dy = b.y - a.y;
  final sx = star.x - a.x, sy = star.y - a.y;
  final length = dx * dx + dy * dy, along = sx * dx + sy * dy;
  if (along <= 0) return sx * sx + sy * sy <= range * range;
  if (along >= length) {
    final ex = star.x - b.x, ey = star.y - b.y;
    return ex * ex + ey * ey <= range * range;
  }
  final beside = sx * dy - sy * dx;
  return beside * beside <= range * range * length;
}
