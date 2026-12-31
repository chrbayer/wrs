import 'battle.dart';
import 'command.dart';
import 'event.dart';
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
      rng = before.rng.clone(),
      events = [for (var i = 0; i < before.players; i++) []];

  final GameState before;
  int number;
  final List<Star> stars;
  List<Fleet> fleets;
  final List<Map<int, Sighting>> memory;
  final List<bool> alive;
  final Rng rng;
  final List<List<GameEvent>> events;
  int? winner;
  late final List<Tally> tallies;

  void _takeOrders(List<List<Command>> orders) {
    for (final (player, commands) in orders.indexed) {
      final start = viewFor(before, player);
      var plan = start;
      for (final command in commands) {
        if (plan.check(command) == null) plan = plan.after(command);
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
      fleets.addAll(plan.fleets.skip(start.fleets.length));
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
      forces[fleet.owner] = (forces[fleet.owner] ?? Force.none) + fleet.force;
      tired[fleet.owner] =
          (tired[fleet.owner] ?? 0) + fleet.force.fighters * fleet.morale;
    }
    // Help arrives before the attackers do.
    var force = star.force + (forces.remove(star.owner) ?? Force.none);
    var holder = star.owner;
    final attackers = [
      for (final player in forces.keys.toList()..sort())
        _Attack(player, forces[player]!, tired[player]!),
    ];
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
      );
      stages.add(stage);
      holder = stage.winner;
      force = stage.attackerWon ? result.attackers : result.defenders;
    }

    var now = star.copyWith(force: force, batteries: batteries);
    if (holder != star.owner) {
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
        (s) => s.attacker == player || s.defender == player,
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
    tallies = tally(stars, fleets, before.players);
    winner = _findWinner();
    for (final (player, known) in memory.indexed) {
      look(stars, player, number, known);
    }
  }

  int? _findWinner() {
    if (alive.where((a) => a).length == 1) return alive.indexOf(true);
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
    winner: winner,
  );
}

/// What one player brings to a star.
class _Attack {
  _Attack(this.player, this.sent, int tired)
    : left = sent,
      morale = sent.fighters == 0 ? 100 : tired ~/ sent.fighters;

  final int player;
  final Force sent;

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
/// sight. Ships there stay unknown, and of batteries only whether there are
/// any; what was counted in a battle is remembered as long as the star does
/// not change hands.
void look(List<Star> stars, int player, int round, Map<int, Sighting> known) {
  final own = [
    for (final s in stars)
      if (s.owner == player) s,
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
      batteries: star.batteries == 0
          ? 0
          : same && before.batteries != 0
          ? before.batteries
          : null,
      force: same ? before.force : null,
      counted: same ? before.counted : null,
    );
  }
}
