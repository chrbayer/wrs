import 'battle.dart';
import 'command.dart';
import 'event.dart';
import 'rng.dart';
import 'rules.dart';
import 'state.dart';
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
      for (final star in plan.ownStars) {
        stars[star.id] = stars[star.id].copyWith(
          force: star.force,
          production: star.production,
          progress: star.progress,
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
    for (final fleet in arriving) {
      forces[fleet.owner] = (forces[fleet.owner] ?? Force.none) + fleet.force;
    }
    // Help arrives before the attackers do.
    var force = star.force + (forces.remove(star.owner) ?? Force.none);
    var holder = star.owner;

    // The strongest attacks first; chance decides between equals, so nobody
    // has an advantage from their place in the list.
    final attackers = forces.keys.toList()..sort();
    rng.shuffle(attackers);
    final order = {for (final (i, p) in attackers.indexed) p: i};
    attackers.sort((a, b) {
      final stronger = forces[b]!.total.compareTo(forces[a]!.total);
      return stronger != 0 ? stronger : order[a]!.compareTo(order[b]!);
    });

    final stages = <Stage>[];
    for (final attacker in attackers) {
      final result = fight(forces[attacker]!, force, rng);
      final stage = Stage(
        attacker: attacker,
        defender: holder,
        attackers: forces[attacker]!,
        defenders: force,
        attackersLeft: result.attackers,
        defendersLeft: result.defenders,
      );
      stages.add(stage);
      holder = stage.winner;
      force = stage.attackerWon ? result.attackers : result.defenders;
    }

    var now = star.copyWith(force: force);
    if (holder != star.owner) {
      final loss = star.owner == null ? 0 : Rules.conquestLoss;
      now = now.copyWith(
        owner: holder,
        rate: star.rate - loss < Rules.minRate
            ? Rules.minRate
            : star.rate - loss,
        production: Production.fighters,
        progress: 0,
      );
    }
    stars[id] = now;
    if (stages.isEmpty) return;

    // Everybody hears about the battle from the moment they are part of it.
    for (var player = 0; player < before.players; player++) {
      final first = stages.indexWhere(
        (s) => s.attacker == player || s.defender == player,
      );
      if (first < 0) continue;
      events[player].add(Battle(id, stages.sublist(first)));
      memory[player][id] = Sighting(
        owner: holder,
        rate: now.rate,
        seen: number + 1,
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
/// sight. Ships there stay unknown; what was counted in a battle is remembered
/// as long as the star does not change hands.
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
      force: same ? before.force : null,
      counted: same ? before.counted : null,
    );
  }
}
