import 'package:wrs_ai/wrs_ai.dart';
import 'package:wrs_app/session/campaign.dart';
import 'package:wrs_app/session/training.dart';
import 'package:wrs_core/wrs_core.dart';

/// Ways to play a mission. They see the whole state, as they only have to
/// show that it can be done.
enum Way { computer, planned, joining, waiting }

/// Plays until the mission is won or lost.
({GameState state, bool isWon}) playMission(
  Mission m,
  Hardness h,
  int seed,
  Way way,
) {
  final run = MissionRun(m, h);
  var s = m.begin(seed, h);
  while (true) {
    final v = viewFor(s, 0);
    if (run.isWon(v)) return (state: s, isWon: true);
    if (run.isLost(v) || !v.alive[0] || v.winner != null || s.round > 150) {
      return (state: s, isWon: false);
    }
    s = resolveRound(s, [
      switch (way) {
        Way.computer => computerCommands(v),
        Way.planned => _ok(v, switch (run.goal) {
          final Hold goal => holding(s, v, goal),
          final goal => planned(s, v, goal),
        }),
        Way.joining => _ok(v, joining(s, v)),
        Way.waiting => const [],
      },
      for (var p = 1; p < m.players; p++)
        computerCommands(viewFor(s, p), m.others[p - 1].character!.tactic),
    ]).state;
  }
}

/// Gathers at the star next to the goal and attacks when that is enough.
List<Command> planned(
  GameState s,
  PlayerView v,
  Goal goal, {
  double odds = 1.5,
}) {
  final base = <Command>[
    if (v.config.pacts &&
        v.config.players > 2 &&
        v.partner == null &&
        v.offers.every((o) => o.from != 0))
      const OfferPact(2, vision: true),
    for (final c in computerCommands(v))
      if (c is OfferPact || c is EndPact || c is RevokeOffer)
        ...[]
      else if (c is SendFleet &&
          v.config.uprisings &&
          !s.stars[c.from].home &&
          goal is ReachRate) ...[
        if (c.force.fighters > s.stars[c.from].rate * 4)
          SendFleet(
            c.from,
            c.to,
            Force(
              fighters: c.force.fighters - s.stars[c.from].rate * 4,
              bombers: c.force.bombers,
            ),
          ),
      ] else
        c,
  ];
  final wanted = switch (goal) {
    Free(:final stars, :final from) =>
      stars.where((i) => s.stars[i].owner == from).toList(),
    TakeStars(:final stars) =>
      stars.where((i) => s.stars[i].owner != 0).toList(),
    Topple(:final player) => [
      for (final t in s.stars)
        if (t.owner == player) t.id,
    ],
    _ => <int>[],
  };
  if (wanted.isEmpty || v.ownStars.isEmpty) return base;
  int d(int a, int b) {
    final x = s.stars[a].x - s.stars[b].x, y = s.stars[a].y - s.stars[b].y;
    return x * x + y * y;
  }

  var target = wanted.first, hub = v.ownStars.first.id;
  for (final t in wanted) {
    for (final o in v.ownStars) {
      if (d(t, o.id) < d(target, hub)) {
        target = t;
        hub = o.id;
      }
    }
  }
  final t = s.stars[target], h = v.stars[hub]!;
  final rounds = h.travelTo(v.stars[target] ?? h, h.force!);
  final left = (t.batteries - h.force!.bombers ~/ 2).clamp(0, 5);
  final need = t.force.total * 1.5 * odds + left * 5 + t.rate * rounds * 1.5;
  final morale = v.config.rules.moraleAfter(rounds) / 100;
  final cmds = <Command>[];
  final used = <int>{};
  if (v.stars.containsKey(target) &&
      h.force!.fighters * morale + h.force!.bombers * 1.5 >= need) {
    cmds.add(SendFleet(hub, target, h.force!));
    used.add(hub);
  }
  for (final c in base) {
    if (c is SendFleet) {
      if (used.contains(c.from) || v.stars[c.to]!.owner != null) continue;
      if (c.from == hub &&
          t.owner != null &&
          d(c.to, target) > d(hub, target)) {
        continue;
      }
      cmds.add(c);
      used.add(c.from);
    } else if (c is! SetProduction || !(c.star == hub && t.batteries > 0)) {
      cmds.add(c);
    }
  }
  if (t.batteries > 0 &&
      h.production != Production.bombers &&
      h.force!.bombers < t.batteries * 2) {
    cmds.add(SetProduction(hub, Production.bombers));
  }
  if (h.production == Production.bombers &&
      h.force!.bombers >= t.batteries * 2) {
    cmds.add(SetProduction(hub, Production.fighters));
  }
  for (final o in v.ownStars) {
    if (o.id == hub || used.contains(o.id)) continue;
    final keep = v.config.uprisings && !s.stars[o.id].home ? o.rate * 3 : 4;
    if (o.force!.fighters - keep < 4) continue;
    // By way of own stars, so that nobody gets tired.
    var to = hub;
    if (o.travelTo(h, o.force!) > 2) {
      for (final w in v.ownStars) {
        if (w.id != o.id &&
            o.travelTo(w, o.force!) <= 2 &&
            d(w.id, hub) < d(o.id, hub) &&
            (to == hub || d(w.id, hub) < d(to, hub))) {
          to = w.id;
        }
      }
    }
    cmds.add(
      SendFleet(
        o.id,
        to,
        Force(fighters: o.force!.fighters - keep, bombers: o.force!.bombers),
      ),
    );
  }
  return cmds;
}

/// Builds batteries on the star to hold and gathers everything there.
List<Command> holding(GameState s, PlayerView v, Hold goal) {
  final id = goal.stars.first, b = v.stars[id]!;
  return [
    if (b.batteries < 4)
      SetProduction(id, Production.battery)
    else
      SetProduction(id, Production.fighters),
    for (final o in v.ownStars)
      if (o.id != id && o.force!.fighters > (o.id == 3 ? 2 : 10))
        SendFleet(
          o.id,
          id,
          Force(fighters: o.force!.fighters - (o.id == 3 ? 2 : 10)),
        ),
  ];
}

/// Offers a pact, joins the attacks of the partner and else plays like the
/// computer, but leaves the partner alone.
List<Command> joining(GameState s, PlayerView v) {
  final joined = <SendFleet>[
    for (final f in v.fleets)
      if (f.owner == 2 && ![0, 2].contains(v.stars[f.to]!.owner))
        for (final o in v.ownStars)
          if (o.force!.fighters > 9 &&
              v.round + o.travelTo(v.stars[f.to]!) == f.arrives)
            SendFleet(o.id, f.to, Force(fighters: o.force!.fighters - 5)),
  ];
  final busy = {for (final c in joined) c.from};
  return [
    if (v.partner == null && v.offers.every((o) => o.from != 0))
      const OfferPact(2, vision: true),
    ...joined,
    for (final c in computerCommands(v))
      if (c is SetProduction ||
          c is SendFleet && !busy.contains(c.from) && v.stars[c.to]?.owner != 2)
        c,
  ];
}

/// Those that are allowed.
List<Command> _ok(PlayerView v, List<Command> all) {
  var now = v;
  final out = <Command>[];
  for (final c in all) {
    if (now.check(c) != null) continue;
    now = now.after(c);
    out.add(c);
  }
  return out;
}
