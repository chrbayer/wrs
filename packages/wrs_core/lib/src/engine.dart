import 'battle.dart';
import 'command.dart';
import 'event.dart';
import 'pact.dart';
import 'rng.dart';
import 'rules.dart';
import 'state.dart';
import 'uprising.dart';
import 'view.dart';

/// The next round and what each player is told about the last one.
class RoundResult {
  const RoundResult(this.state, this.events);

  final GameState state;

  /// Per player, only what they may know.
  final List<List<GameEvent>> events;
}

/// Plays one round. [orders] holds the commands of each player, which all
/// refer to the beginning of the round. Impossible ones are left out.
///
/// A round is a fixed sequence of phases. Further rules become a phase of
/// their own or a part of one of these.
RoundResult resolveRound(GameState state, List<List<Command>> orders) {
  if (state.winner != null) throw StateError('The game is over');
  if (orders.length != state.players) {
    throw ArgumentError.value(orders.length, 'orders');
  }
  final round = _Round(state);
  round
    .._takeOrders(orders)
    .._talk()
    .._produce()
    .._rise()
    .._land()
    .._begin();
  return RoundResult(round._result(), round.events);
}

class _Round {
  _Round(this.before)
    : number = before.round,
      stars = [...before.stars],
      fleets = [...before.fleets],
      memory = [
        for (final m in before.memory) {...m},
      ],
      alive = [...before.alive],
      pacts = [...before.pacts],
      offers = [...before.offers],
      deeds = [...before.deeds],
      rng = before.rng.clone(),
      events = [for (var i = 0; i < before.players; i++) []];

  final GameState before;
  int number;
  final List<Star> stars;
  List<Fleet> fleets;
  final List<Map<int, Sighting>> memory;
  final List<bool> alive;
  final List<Pact> pacts;
  final List<Offer> offers;
  final List<Deeds> deeds;

  /// What the players say to each other, with who says it.
  final said = <(int, Command)>[];
  final Rng rng;
  final List<List<GameEvent>> events;
  int? winner;
  late final List<Tally> tallies;

  void _takeOrders(List<List<Command>> orders) {
    for (final (player, commands) in orders.indexed) {
      final start = viewFor(before, player);
      var plan = start;
      for (final command in commands) {
        if (plan.check(command) != null) continue;
        plan = plan.after(command);
        if (command is OfferPact ||
            command is RevokeOffer ||
            command is EndPact) {
          said.add((player, command));
        }
      }
      for (final transfer in plan.transfers) {
        plan = plan.after(transfer);
      }
      for (final star in plan.ownStars) {
        stars[star.id] = stars[star.id].copyWith(
          force: star.force,
          production: star.production,
          progress: star.progress,
          transfer: () => star.transfer,
        );
      }
      for (final fleet in plan.fleets.skip(start.fleets.length)) {
        fleets.add(fleet);
        if (fleet.owner != player) {
          events[fleet.owner].add(Gift(fleet.to, player, fleet.force));
        }
      }
    }
  }

  Pact? _pactOf(int? player) => player == null
      ? null
      : pacts.where((p) => p.partnerOf(player) != null).firstOrNull;

  bool _allied(int player, int? other) =>
      other != null && _pactOf(player)?.partnerOf(player) == other;

  /// Offers and pacts. Those of all players count at the same time.
  void _talk() {
    void news(int to, PactChange change, int about, [int? round]) =>
        events[to].add(PactNews(change, about, round: round));
    for (final (player, command) in said) {
      if (command case RevokeOffer(:final other)) {
        final had = offers.any((o) => o.from == other && o.to == player);
        offers.removeWhere(
          (o) =>
              o.from == player && o.to == other ||
              o.from == other && o.to == player,
        );
        if (had) news(other, PactChange.turnedDown, player);
      } else if (command is EndPact) {
        final i = pacts.indexWhere((p) => p.partnerOf(player) != null);
        if (pacts[i].ends != null) continue;
        final round = number + 1 + Rules.noticeRounds;
        pacts[i] = pacts[i].ending(round, player);
        news(pacts[i].partnerOf(player)!, PactChange.ending, player, round);
      }
    }
    final fresh = <Offer>[];
    for (final (player, command) in said) {
      if (command case OfferPact(:final to, :final vision)) {
        final offer = Offer(
          player,
          to,
          vision: vision,
          until: number + 1 + Rules.offerRounds,
        );
        offers
          ..removeWhere((o) => o.from == player && o.to == to)
          ..add(offer);
        fresh.add(offer);
      }
    }
    for (final offer in fresh) {
      final back = offers
          .where((o) => o.from == offer.to && o.to == offer.from)
          .firstOrNull;
      // Any of the two may have found somebody else in the meantime.
      if (back == null ||
          _pactOf(offer.from) != null ||
          _pactOf(offer.to) != null) {
        continue;
      }
      pacts.add(
        Pact(offer.from, offer.to, vision: offer.vision && back.vision),
      );
      news(offer.from, PactChange.made, offer.to);
      news(offer.to, PactChange.made, offer.from);
    }
    // Whoever has a pact is no longer looking for one.
    offers.removeWhere((o) => _pactOf(o.from) != null);
    for (final offer in fresh) {
      if (offers.contains(offer)) {
        news(offer.to, PactChange.offered, offer.from);
      }
    }
  }

  void _produce() {
    for (final (i, star) in stars.indexed) {
      final owner = star.owner;
      if (owner == null) continue;
      switch (star.production) {
        case Production.fighters:
          stars[i] = star.copyWith(
            force: star.force + Force(fighters: star.rate),
          );
          deeds[owner] += Deeds(built: star.rate);
        case Production.upgrade:
          if (star.progress + 1 < star.rate) {
            stars[i] = star.copyWith(progress: star.progress + 1);
            continue;
          }
          final rate = star.rate + 1;
          stars[i] = star.copyWith(
            rate: rate,
            progress: 0,
            production: rate >= Rules.upgradeUntil ? Production.fighters : null,
          );
          events[owner].add(Upgraded(i, rate));
        case Production.bombers:
          final done = star.progress + 1 >= Rules.bomberRounds;
          stars[i] = star.copyWith(
            progress: done ? 0 : star.progress + 1,
            force: done ? star.force + Force(bombers: star.rate) : null,
          );
          if (done) deeds[owner] += Deeds(built: star.rate);
        case Production.battery:
          final batteries = star.batteries + 1;
          final spent = star.progress + star.rate;
          if (spent < batteries * Rules.batteryCost) {
            stars[i] = star.copyWith(progress: spent);
            continue;
          }
          stars[i] = star.copyWith(
            batteries: batteries,
            progress: 0,
            production: batteries >= Rules.batteriesUntil
                ? Production.fighters
                : null,
          );
          events[owner].add(Fortified(i, batteries));
      }
    }
  }

  /// Stars of players who have become too strong try to get free.
  void _rise() {
    if (!before.config.uprisings) return;
    final chances = [
      for (var p = 0; p < before.players; p++)
        unrest(stars, fleets, alive, number, p),
    ];
    for (final (owner, own) in chances.indexed) {
      for (final MapEntry(key: id, value: chance) in own.entries) {
        if (rng.nextInt(1000) >= chance) continue;
        final star = stars[id];
        // The people know their star as well as the garrison does.
        final rebels = Force(fighters: star.rate * Rules.rebels);
        final end = fight(rebels, star.force, rng, defense: 100);
        final free = !end.attackers.isEmpty;
        deeds[owner] += Deeds(
          lost: free ? 1 : 0,
          calmed: free ? 0 : 1,
          shipsLost: star.force.total - end.defenders.total,
          destroyed: rebels.total - end.attackers.total,
        );
        stars[id] =
            (free
                    ? star.freed(end.attackers)
                    : star.copyWith(force: end.defenders))
                .copyWith(calmUntil: number + Rules.calmRounds);
        events[owner].add(
          Uprising(
            id,
            rebels: rebels,
            garrison: star.force,
            left: free ? end.attackers : end.defenders,
            free: free,
          ),
        );
        if (free) {
          memory[owner][id] = Sighting(
            owner: null,
            rate: star.rate,
            seen: number + 1,
            batteries: stars[id].batteries,
            force: end.attackers,
            counted: number + 1,
          );
        }
      }
    }
  }

  void _land() {
    final landing = <int, List<Fleet>>{};
    final flying = <Fleet>[];
    for (final fleet in fleets) {
      if (fleet.arrives <= number + 1) {
        (landing[fleet.to] ??= []).add(fleet);
      } else {
        flying.add(fleet);
      }
    }
    fleets = flying;
    for (final id in landing.keys.toList()..sort()) {
      _landAt(id, landing[id]!);
    }
  }

  void _landAt(int id, List<Fleet> arriving) {
    final star = stars[id];
    final forces = <int, Force>{};
    final tired = <int, int>{};
    for (final fleet in arriving) {
      if (_allied(fleet.owner, star.owner)) {
        _sendBack(fleet, fleet.force);
        continue;
      }
      forces[fleet.owner] = (forces[fleet.owner] ?? Force.none) + fleet.force;
      tired[fleet.owner] =
          (tired[fleet.owner] ?? 0) +
          fleet.force.fighters *
              before.config.rules.moraleAfter(fleet.arrives - fleet.departed);
    }
    // Help arrives before the attackers do.
    var force = star.force + (forces.remove(star.owner) ?? Force.none);
    var holder = star.owner;
    final attackers = <_Attack>[];
    for (final player in forces.keys.toList()..sort()) {
      final own = forces[player]!;
      final other = _pactOf(player)?.partnerOf(player);
      final help = forces[other];
      if (help == null) {
        attackers.add(_Attack(player, own, tired[player]!));
        continue;
      }
      // Partners fight as one, and the stronger one of them leads.
      final mine = own.attack(), theirs = help.attack();
      if (mine < theirs || mine == theirs && player > other!) continue;
      attackers.add(
        _Attack(
          player,
          own + help,
          tired[player]! + tired[other]!,
          helper: other,
          help: help,
        ),
      );
    }
    // Chance decides between equals, so nobody has an advantage from their
    // place in the list.
    rng.shuffle(attackers);
    _strongestFirst(attackers);

    // The batteries shoot at everybody before anybody lands.
    var batteries = star.batteries;
    for (final a in attackers) {
      final result = bombard(a.sent, batteries);
      a
        ..left = result.left
        ..batteriesLost = batteries - result.batteries;
      batteries = result.batteries;
    }
    _strongestFirst(attackers);
    final raiders = attackers.fold(0, (sum, a) => sum + a.left.bombers);
    var loss = star.owner == null ? 0 : raidLoss(raiders, force.total);

    final stages = <Stage>[];
    for (final a in [
      // Whoever has been shot down meets nobody but the first defender.
      ...attackers.where((a) => a.left.isEmpty),
      ...attackers.where((a) => !a.left.isEmpty),
    ]) {
      final result = fight(
        a.left,
        force,
        rng,
        morale: a.morale,
        defense: before.config.balance.defense,
      );
      final stage = Stage(
        attacker: a.player,
        defender: holder,
        attackers: a.sent,
        defenders: force,
        attackersLeft: result.attackers,
        defendersLeft: result.defenders,
        shotDown: a.sent - a.left,
        batteriesLost: a.batteriesLost,
        morale: a.morale,
        helper: a.helper,
      );
      stages.add(stage);
      _countBattle(stage, a);
      holder = stage.winner;
      force = stage.attackerWon ? result.attackers : result.defenders;
    }

    // The leader has the star, and what is left of the helper flies home.
    final homeward = <(Fleet, Force)>[];
    for (final a in attackers) {
      final helper = a.helper;
      if (helper == null || a.player != holder || holder == star.owner) {
        continue;
      }
      int share(int left, int help, int all) =>
          all == 0 ? 0 : left * help ~/ all;
      final home = Force(
        fighters: share(force.fighters, a.help.fighters, a.sent.fighters),
        bombers: share(force.bombers, a.help.bombers, a.sent.bombers),
      );
      if (home.isEmpty) continue;
      force -= home;
      homeward.add((
        arriving
            .where((f) => f.owner == helper)
            .reduce((x, y) => y.force.total > x.force.total ? y : x),
        home,
      ));
    }

    var now = star.copyWith(force: force, batteries: batteries);
    if (holder != star.owner) {
      _countTaken(star, attackers.firstWhere((a) => a.player == holder));
      if (star.owner != null) loss += Rules.conquestLoss;
      now = now.copyWith(
        owner: holder,
        batteries: batteries ~/ 2,
        production: Production.fighters,
        progress: 0,
        transfer: () => null,
      );
    }
    final rate = star.rate - loss;
    now = now.copyWith(rate: rate < Rules.minRate ? Rules.minRate : rate);
    stars[id] = now;
    if (stages.isEmpty) return;

    // Everybody hears about the battle from the moment they are part of it.
    for (var player = 0; player < before.players; player++) {
      final first = stages.indexWhere(
        (s) =>
            s.attacker == player || s.defender == player || s.helper == player,
      );
      if (first < 0) continue;
      events[player].add(
        Battle(id, stages.sublist(first), rateLost: star.rate - now.rate),
      );
      memory[player][id] = Sighting(
        owner: holder,
        rate: now.rate,
        seen: number + 1,
        batteries: now.batteries,
        force: force,
        counted: number + 1,
      );
    }
    // After the battle in the report as well.
    for (final (fleet, home) in homeward) {
      _sendBack(fleet, home);
    }
  }

  void _countBattle(Stage s, _Attack by) {
    final won = s.attackerWon;
    final fallen = s.attackers.total - s.attackersLeft.total;
    final destroyed = s.defenders.total - s.defendersLeft.total;
    // Partners share both by what they have brought.
    final sent = by.sent.total, help = by.help.total;
    void attack(int player, int fallen, int destroyed) =>
        deeds[player] += Deeds(
          attacksWon: won ? 1 : 0,
          attacksLost: won ? 0 : 1,
          shipsLost: fallen,
          destroyed: destroyed,
        );
    final fallenHelp = fallen * help ~/ sent;
    final destroyedHelp = destroyed * help ~/ sent;
    attack(by.player, fallen - fallenHelp, destroyed - destroyedHelp);
    if (by.helper case final helper?) attack(helper, fallenHelp, destroyedHelp);
    if (s.defender case final defender?) {
      deeds[defender] += Deeds(
        defencesWon: won ? 0 : 1,
        defencesLost: won ? 1 : 0,
        shipsLost: destroyed,
        destroyed: fallen,
      );
    }
  }

  void _countTaken(Star star, _Attack by) {
    final isFortress = star.batteries >= Rules.maxBatteries;
    deeds[by.player] += Deeds(
      taken: 1,
      fortresses: isFortress ? 1 : 0,
      together: by.helper == null ? 0 : 1,
    );
    if (by.helper case final helper?) deeds[helper] += const Deeds(together: 1);
    if (star.owner case final owner?) deeds[owner] += const Deeds(lost: 1);
  }

  /// [force] of a fleet that has just arrived goes back where it came from.
  void _sendBack(Fleet fleet, Force force) {
    fleets.add(
      Fleet(
        owner: fleet.owner,
        from: fleet.to,
        to: fleet.from,
        force: force,
        departed: number + 1,
        arrives: number + 1 + fleet.arrives - fleet.departed,
      ),
    );
    events[fleet.owner].add(TurnedBack(fleet.to, force));
  }

  /// Opens the next round: who is still there, who has won, who sees what.
  void _begin() {
    number++;
    for (var player = 0; player < before.players; player++) {
      if (!alive[player]) continue;
      alive[player] =
          stars.any((s) => s.owner == player) ||
          fleets.any((f) => f.owner == player);
      if (alive[player]) continue;
      for (final list in events) {
        list.add(PlayerOut(player));
      }
    }
    _endPacts();
    tallies = tally(stars, fleets, before.players);
    winner = _findWinner();
    for (final (player, known) in memory.indexed) {
      look(stars, friendsOf(player, _pactOf(player)), player, number, known);
    }
  }

  void _endPacts() {
    offers.removeWhere(
      (o) => o.until <= number || !alive[o.from] || !alive[o.to],
    );
    final left = alive.where((a) => a).length;
    for (final pact in [...pacts]) {
      final both = [pact.a, pact.b];
      if (!both.every((p) => alive[p])) {
        pacts.remove(pact);
      } else if (pact.ends case final ends? when ends <= number) {
        pacts.remove(pact);
        for (final p in both) {
          events[p].add(PactNews(PactChange.over, pact.partnerOf(p)!));
        }
      } else if (pact.ends == null && left == 2) {
        // Nobody else is left, and only one can win.
        final round = number + Rules.noticeRounds;
        pacts[pacts.indexOf(pact)] = pact.ending(round, null);
        for (final p in both) {
          events[p].add(
            PactNews(PactChange.ending, pact.partnerOf(p)!, round: round),
          );
        }
      }
    }
  }

  int? _findWinner() {
    // Who plays alone from the beginning has another goal.
    if (before.players > 1 && alive.where((a) => a).length == 1) {
      return alive.indexOf(true);
    }
    final share = before.config.victory.sharePercent;
    if (share == null) return null;
    final total = stars.fold(0, (sum, s) => sum + s.rate);
    // Only one can have more than half.
    final winner = tallies.indexWhere((t) => t.rate * 100 >= total * share);
    return winner < 0 ? null : winner;
  }

  GameState _result() => GameState(
    config: before.config,
    round: number,
    stars: stars,
    fleets: fleets,
    memory: memory,
    alive: alive,
    history: [...before.history, tallies],
    rng: rng,
    deeds: deeds,
    pacts: pacts,
    offers: offers,
    winner: winner,
  );
}

/// What one player brings to a star, or two partners together.
class _Attack {
  _Attack(
    this.player,
    this.sent,
    int tired, {
    this.helper,
    this.help = Force.none,
  }) : left = sent,
       morale = sent.fighters == 0 ? 100 : tired ~/ sent.fighters;

  final int player;
  final Force sent;

  /// The partner and their part of [sent].
  final int? helper;
  final Force help;

  /// The average of all fighters, in percent.
  final int morale;

  /// After the batteries have fired.
  Force left;
  int batteriesLost = 0;
}

/// Keeps the order of equals.
void _strongestFirst(List<_Attack> attacks) {
  final order = {for (final (i, a) in attacks.indexed) a: i};
  attacks.sort((a, b) {
    final stronger = b.left.attack(b.morale).compareTo(a.left.attack(a.morale));
    return stronger != 0 ? stronger : order[a]!.compareTo(order[b]!);
  });
}

/// The size of all players.
List<Tally> tally(List<Star> stars, List<Fleet> fleets, int players) => [
  for (var p = 0; p < players; p++)
    Tally(
      stars.where((s) => s.owner == p).length,
      stars.fold(0, (sum, s) => s.owner == p ? sum + s.force.total : sum) +
          fleets.fold(0, (sum, f) => f.owner == p ? sum + f.force.total : sum),
      stars.fold(0, (sum, s) => s.owner == p ? sum + s.rate : sum),
    ),
];

/// Updates what [player] has [known] of other stars with all that are in
/// sight of [friends]. Ships there stay unknown; what was counted in a battle
/// is remembered as long as the star does not change hands.
void look(
  List<Star> stars,
  Set<int> friends,
  int player,
  int round,
  Map<int, Sighting> known,
) {
  final own = [
    for (final s in stars)
      if (friends.contains(s.owner)) s,
  ];
  for (final star in stars) {
    if (star.owner == player) {
      known.remove(star.id);
      continue;
    }
    final inSight = own.any((o) {
      final dx = o.x - star.x, dy = o.y - star.y;
      return dx * dx + dy * dy <= Rules.sight * Rules.sight;
    });
    if (!inSight) continue;
    final before = known[star.id];
    final same = before != null && before.owner == star.owner;
    known[star.id] = Sighting(
      owner: star.owner,
      rate: star.rate,
      seen: round,
      batteries: star.batteries,
      force: same ? before.force : null,
      counted: same ? before.counted : null,
    );
  }
}
