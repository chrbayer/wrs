import 'rng.dart';
import 'rules.dart';
import 'state.dart';

typedef Fight = ({Force attackers, Force defenders});

/// Lets two forces shoot at each other until one of them is gone. Both shoot
/// at the same time. Returns who is left.
Fight fight(Force attackers, Force defenders, Rng rng) {
  var a = attackers.fighters, d = defenders.fighters;
  while (a > 0 && d > 0) {
    final lostByDefender = _hits(a, rng);
    final lostByAttacker = _hits(d * Rules.defenderPercent ~/ 100, rng);
    d = _left(d, lostByDefender);
    a = _left(a, lostByAttacker);
  }
  return (attackers: Force(fighters: a), defenders: Force(fighters: d));
}

int _hits(int shots, Rng rng) {
  var hits = 0;
  for (var i = 0; i < shots; i++) {
    if (rng.chance(Rules.hitPercent)) hits++;
  }
  return hits;
}

int _left(int ships, int hits) => hits >= ships ? 0 : ships - hits;

/// How likely [attackers] take a star from [defenders], in percent. Found out
/// by trying, always with the same result for the same numbers.
int winChance(Force attackers, Force defenders) {
  if (attackers.isEmpty) return 0;
  if (defenders.isEmpty) return 100;
  const tries = 400;
  final rng = Rng(1);
  var won = 0;
  for (var i = 0; i < tries; i++) {
    if (!fight(attackers, defenders, rng).attackers.isEmpty) won++;
  }
  // Nothing is certain as long as there is somebody to shoot back.
  return (won * 100 / tries).round().clamp(1, 99);
}
