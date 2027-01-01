import 'rng.dart';
import 'rules.dart';
import 'state.dart';

typedef Fight = ({Force attackers, Force defenders});

/// What an arriving fleet and [batteries] do to each other before the battle.
/// The bombers destroy batteries first, and those that remain shoot. Fighters
/// shield the bombers.
({Force left, int batteries}) bombard(Force fleet, int batteries) {
  final remaining = _left(batteries, fleet.bombers ~/ Rules.bombersPerBattery);
  final shots = remaining * Rules.batteryKills;
  final fighters = _left(fleet.fighters, shots);
  final rest = shots - (fleet.fighters - fighters);
  return (
    left: Force(fighters: fighters, bombers: _left(fleet.bombers, rest ~/ 2)),
    batteries: remaining,
  );
}

/// Lets two forces shoot at each other until one of them is gone. Both shoot
/// at the same time, and bombers are hit first. Returns who is left.
/// [morale] of the attackers and [defense] in percent.
Fight fight(
  Force attackers,
  Force defenders,
  Rng rng, {
  int morale = 100,
  int defense = 150,
}) {
  var a = attackers, d = defenders;
  while (!a.isEmpty && !d.isEmpty) {
    // Alone, a tired or weak ship still shoots.
    final lostByDefender = _hits(_atLeastOne(a.attack(morale)), rng);
    final lostByAttacker = _hits(_atLeastOne(d.defense(defense)), rng);
    d = _hit(d, lostByDefender);
    a = _hit(a, lostByAttacker);
  }
  return (attackers: a, defenders: d);
}

int _atLeastOne(int shots) => shots < 1 ? 1 : shots;

int _hits(int shots, Rng rng) {
  var hits = 0;
  for (var i = 0; i < shots; i++) {
    if (rng.chance(Rules.hitPercent)) hits++;
  }
  return hits;
}

Force _hit(Force force, int hits) {
  final bombers = _left(force.bombers, hits);
  return Force(
    fighters: _left(force.fighters, hits - (force.bombers - bombers)),
    bombers: bombers,
  );
}

int _left(int ships, int hits) => hits >= ships ? 0 : ships - hits;

/// How much a star loses of its rate to the [bombers] over it.
int raidLoss(int bombers, int defenders) {
  if (bombers < Rules.minRaiders || defenders == 0) return 0;
  final loss = (bombers + defenders - 1) ~/ defenders;
  return loss > Rules.maxRaidLoss ? Rules.maxRaidLoss : loss;
}

/// How likely [attackers] take a star from [defenders], in percent. Found out
/// by trying, always with the same result for the same numbers.
int winChance(
  Force attackers,
  Force defenders, {
  int batteries = 0,
  int morale = 100,
  int defense = 150,
}) {
  final left = bombard(attackers, batteries).left;
  if (left.isEmpty) return 0;
  if (defenders.isEmpty) return 100;
  const tries = 400;
  final rng = Rng(1);
  var won = 0;
  for (var i = 0; i < tries; i++) {
    final end = fight(left, defenders, rng, morale: morale, defense: defense);
    if (!end.attackers.isEmpty) won++;
  }
  // Nothing is certain as long as there is somebody to shoot back.
  return (won * 100 / tries).round().clamp(1, 99);
}
