import 'dart:math';

import 'package:wrs_core/wrs_core.dart';

/// How a computer player weighs things up. Further characters are further
/// sets of numbers, not further programs.
class Tactic {
  const Tactic({
    this.reserve = 0,
    this.outpostReserve = 0,
    this.neutralOdds = 1.9,
    this.attackOdds = 1.3,
    this.stockForUpgrade = 40,
    this.upgradeTo = 4,
    this.attackReach = 3,
    this.batteries = 1,
    this.batteryStock = 20,
    this.bombers = 8,
    this.siegeFrom = 3,
    this.caution = 0,
  });

  static const balanced = Tactic();

  /// Ships that stay at a star with enemies around, and at any other.
  final int reserve, outpostReserve;

  /// How many times as strong an attack has to be, against neutral stars and
  /// against players.
  final double neutralOdds, attackOdds;

  /// A star at the border upgrades only with this many ships.
  final int stockForUpgrade;

  /// The rate up to which quiet stars are upgraded.
  final int upgradeTo;

  /// The furthest attack on a player, in rounds.
  final int attackReach;

  /// Batteries at stars next to an enemy, once as many ships are there.
  final int batteries, batteryStock;

  /// Bombers wanted at a star next to an enemy with [siegeFrom] batteries.
  final int bombers, siegeFrom;

  /// How much of the size of a fleet on the radar stays at home against it.
  final double caution;

  /// The same with one other number, for measuring.
  Tactic change(String name, num value) {
    final numbers = _toMap();
    if (!numbers.containsKey(name)) throw ArgumentError.value(name, 'name');
    numbers[name] = value;
    int whole(String name) => numbers[name]!.toInt();
    return Tactic(
      reserve: whole('reserve'),
      outpostReserve: whole('outpostReserve'),
      neutralOdds: numbers['neutralOdds']!.toDouble(),
      attackOdds: numbers['attackOdds']!.toDouble(),
      stockForUpgrade: whole('stockForUpgrade'),
      upgradeTo: whole('upgradeTo'),
      attackReach: whole('attackReach'),
      batteries: whole('batteries'),
      batteryStock: whole('batteryStock'),
      bombers: whole('bombers'),
      siegeFrom: whole('siegeFrom'),
      caution: numbers['caution']!.toDouble(),
    );
  }

  Map<String, num> _toMap() => {
    'reserve': reserve,
    'outpostReserve': outpostReserve,
    'neutralOdds': neutralOdds,
    'attackOdds': attackOdds,
    'stockForUpgrade': stockForUpgrade,
    'upgradeTo': upgradeTo,
    'attackReach': attackReach,
    'batteries': batteries,
    'batteryStock': batteryStock,
    'bombers': bombers,
    'siegeFrom': siegeFrom,
    'caution': caution,
  };
}

/// The computer players to choose from. The names are part of saved games.
enum Character {
  balanced(Tactic.balanced),

  /// Attacks early and rarely upgrades.
  rush(Tactic(attackOdds: 1.2, upgradeTo: 2, batteries: 0)),

  /// Fortifies its border and attacks only when it is sure to win.
  fortress(Tactic(batteries: 4, batteryStock: 25)),

  /// Upgrades first and lives on its production later.
  economy(Tactic(attackOdds: 1.2, upgradeTo: 5));

  const Character(this.tactic);

  final Tactic tactic;
}

/// The commands of a computer player for this round. Remembers nothing, so it
/// can take over any place at any time, and always decides the same.
List<Command> computerCommands(
  PlayerView view, [
  Tactic tactic = Tactic.balanced,
]) => _Turn(view, tactic)._run();

class _Turn {
  _Turn(this.view, this.tactic);

  PlayerView view;
  final Tactic tactic;
  final commands = <Command>[];

  /// Stars that have sent or been given something to do in this round.
  final _busy = <int>{};

  List<Command> _run() {
    if (view.winner != null || !view.alive[view.player]) return commands;
    _attack();
    _expand();
    _moveUp();
    _produce();
    return commands;
  }

  void _give(Command command) {
    if (view.check(command) != null) return;
    view = view.after(command);
    commands.add(command);
  }

  bool _isEnemy(StarView s) => s.owner != null && s.owner != view.player;

  static bool _near(StarView a, StarView b) =>
      a.distanceSquared(b) <= Rules.sight * Rules.sight;

  bool _sees(StarView star, bool Function(StarView) what) => view.stars.values
      .any((o) => o.id != star.id && _near(star, o) && what(o));

  bool _atFront(StarView star) => _sees(star, _isEnemy);
  bool _atBorder(StarView star) => _sees(star, (o) => o.owner != view.player);

  /// Compared with the standard, for which the odds were measured.
  double get _defense => view.config.balance.defense / Balance.standard.defense;

  /// Ships already on their way to a star.
  int _coming(int star) => view.ownFleets.fold(
    0,
    (sum, f) => f.to == star ? sum + f.force.total : sum,
  );

  /// Ships to expect at the star of somebody else after [rounds].
  double _strength(StarView star, int rounds) {
    final counted = star.force?.total;
    if (star.owner == null) {
      return (counted ?? star.rate * 3.5).toDouble();
    }
    if (counted == null) return star.rate * (3.0 + rounds);
    final age = view.round - (star.counted ?? view.round);
    // Most of what is built does not stay where it was built.
    return counted + star.rate * (min(age, 4) + rounds).toDouble();
  }

  /// Ships on the radar that may be on their way to a star.
  int _threat(StarView star) {
    int distance(int x, int y) {
      final dx = star.x - x, dy = star.y - y;
      return dx * dx + dy * dy;
    }

    var ships = 0;
    for (final b in view.blips) {
      final now = distance(b.x, b.y);
      final comes = switch (b.before) {
        (:final x, :final y) => now < distance(x, y),
        null => true,
      };
      if (comes && now <= Rules.fighterSpeed * Rules.fighterSpeed) {
        ships += b.size.from * 3 ~/ 2;
      }
    }
    return ships;
  }

  /// What can leave a star.
  Force _spare(StarView star) => Force(
    fighters: max(
      0,
      star.force!.fighters -
          (_atFront(star) ? tactic.reserve : tactic.outpostReserve) -
          (_threat(star) * tactic.caution).round(),
    ),
    bombers: star.force!.bombers,
  );

  /// How many batteries to expect at the star of somebody else.
  int _batteries(StarView star) => star.batteries ?? 1;

  /// Fighters lost to them, no matter how many come.
  int _tollOf(StarView star) => _batteries(star) * Rules.batteryKills;

  void _send(StarView from, StarView to, Force ships) {
    _give(SendFleet(from.id, to.id, ships));
    _busy.add(from.id);
  }

  /// Attacks other players wherever enough ships can arrive together.
  void _attack() {
    while (true) {
      _Plan? best;
      for (final target in view.stars.values.where(_isEnemy)) {
        if (_coming(target.id) > 0) continue;
        for (var rounds = 1; rounds <= tactic.attackReach; rounds++) {
          final from = [
            for (final s in view.ownStars)
              if (!_busy.contains(s.id) &&
                  !_spare(s).isEmpty &&
                  s.travelTo(target, _spare(s)) == rounds)
                s,
          ];
          final ships = from.fold(
            0,
            (sum, s) => sum + _spare(s).attack(moraleAfter(rounds)),
          );
          final needed =
              _strength(target, rounds) * _defense * tactic.attackOdds +
              _tollOf(target);
          if (ships == 0 || ships < needed) continue;
          final value = target.rate / (needed + 5) / rounds;
          if (best == null || value > best.value) {
            best = _Plan(target, from, value);
          }
        }
      }
      if (best == null) return;
      for (final s in best.from) {
        _send(s, best.target, _spare(s));
      }
    }
  }

  /// Takes neutral stars, the most productive and closest first.
  void _expand() {
    final enemies = view.stars.values.where(_isEnemy).toList();
    while (true) {
      StarView? from, to;
      var best = 0.0;
      for (final target in view.stars.values) {
        if (target.owner != null || _coming(target.id) > 0) continue;
        for (final star in view.ownStars) {
          if (_busy.contains(star.id)) continue;
          final rounds = star.travelTo(target);
          final needed =
              _strength(target, rounds) *
                  _defense *
                  tactic.neutralOdds *
                  100 /
                  moraleAfter(rounds) +
              _tollOf(target);
          if (_spare(star).fighters < needed) continue;
          var value = target.rate / rounds / rounds;
          // What lies next to an enemy is hard to hold.
          if (enemies.any((e) => _near(e, target))) value *= 0.7;
          if (value > best) {
            best = value;
            from = star;
            to = target;
          }
        }
      }
      if (from == null || to == null) return;
      _send(from, to, Force(fighters: _spare(from).fighters));
    }
  }

  /// Sends ships from quiet stars towards those that need them.
  void _moveUp() {
    final own = view.ownStars.toList();
    var goals = own.where(_atFront).toList();
    if (goals.isEmpty) goals = own.where(_atBorder).toList();
    if (goals.isEmpty) return;
    for (final star in own) {
      if (_busy.contains(star.id) || goals.any((g) => g.id == star.id)) {
        continue;
      }
      // At the border, ships wait until they are enough for a neutral star.
      if (_atBorder(star) && star.force!.total < 25) continue;
      final spare = _spare(star);
      if (spare.total < 6) continue;
      goals.sort((a, b) {
        final closer = star
            .distanceSquared(a)
            .compareTo(star.distanceSquared(b));
        return closer != 0 ? closer : a.id.compareTo(b.id);
      });
      _send(star, goals.first, spare);
    }
  }

  /// Bombers wear down a fortress next door, batteries protect against attacks
  /// from there. Quiet stars are upgraded, as that pays off only after a while.
  void _produce() {
    for (final star in view.ownStars.toList()) {
      if (_atFront(star)) {
        final fortress = _sees(
          star,
          (o) => _isEnemy(o) && _batteries(o) >= tactic.siegeFrom,
        );
        final wanted = star.force!.bombers < tactic.bombers && fortress
            ? Production.bombers
            : star.batteries! < tactic.batteries &&
                  star.force!.total >= tactic.batteryStock
            ? Production.battery
            : null;
        if (wanted != null) {
          if (star.production != wanted) _give(SetProduction(star.id, wanted));
          continue;
        }
        if (star.production == Production.bombers ||
            star.production == Production.battery) {
          _give(SetProduction(star.id, Production.fighters));
          continue;
        }
      }
      if (star.production != Production.fighters) {
        if (_atFront(star) && star.force!.total < tactic.reserve) {
          _give(SetProduction(star.id, Production.fighters));
        }
        continue;
      }
      if (star.rate >= tactic.upgradeTo) continue;
      final quiet = !_atBorder(star);
      if (quiet || star.force!.total >= tactic.stockForUpgrade) {
        _give(SetProduction(star.id, Production.upgrade));
      }
    }
  }
}

class _Plan {
  _Plan(this.target, this.from, this.value);

  final StarView target;
  final List<StarView> from;
  final double value;
}
