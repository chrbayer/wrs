import 'rules.dart';
import 'state.dart';

/// The chance of an uprising in this round for the stars of [player], in
/// thousandths, by number. Whoever is much stronger than the average has to
/// expect them; batteries keep a star quiet.
Map<int, int> unrest(
  List<Star> stars,
  List<Fleet> fleets,
  List<bool> alive,
  int round,
  int player,
) {
  final strength = List.filled(alive.length, 0);
  int ships(Force f) => f.attack() * Rules.strengthShips ~/ 10;
  for (final s in stars) {
    if (s.owner case final owner?) {
      strength[owner] +=
          Rules.strengthStar +
          ships(s.force) +
          s.rate * Rules.strengthRate ~/ 10;
    }
  }
  for (final f in fleets) {
    strength[f.owner] += ships(f.force);
  }
  final all = strength.fold(0, (sum, s) => sum + s);
  if (all == 0) return const {};
  final players = alive.where((a) => a).length;
  final share = strength[player] * players * 100 ~/ all;
  final excess = share - Rules.calmStrength;
  final own = [
    for (final s in stars)
      if (s.owner == player) s,
  ];
  if (excess <= 0 || own.length < 2) return const {};
  final rates = own.fold(0, (sum, s) => sum + s.rate);
  return {
    for (final s in own)
      if (!s.home && round >= s.calmUntil && s.batteries < Rules.maxBatteries)
        // Productive stars have more to win.
        s.id:
            excess *
            Rules.unrest *
            s.rate *
            own.length *
            (Rules.maxBatteries - s.batteries) ~/
            (rates * Rules.maxBatteries),
  };
}
