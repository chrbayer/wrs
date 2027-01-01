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
    this.trust = 1.3,
    this.most = 4,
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

  /// How much more another player may produce to be wanted as a partner, as
  /// far as is known. 0 means no pacts at all.
  final double trust;

  /// How many times the needed ships an attack has at most. The others stay
  /// and can attack elsewhere, or two huge fleets would chase each other's
  /// empty stars forever.
  final double most;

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
      trust: numbers['trust']!.toDouble(),
      most: numbers['most']!.toDouble(),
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
    'trust': trust,
    'most': most,
  };
}

/// The computer players to choose from. The names are part of saved games.
enum Character {
  balanced(Tactic.balanced),

  /// Attacks early and rarely upgrades.
  rush(Tactic(attackOdds: 1.2, upgradeTo: 2, batteries: 0, trust: 0)),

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

/// An attack that is possible now, for somebody else to choose from.
class AttackOption {
  const AttackOption(
    this.target,
    this.from, {
    required this.rounds,
    required this.guess,
    required this.chance,
  });

  final StarView target;

  /// What each star sends. All arrive in the same round.
  final Map<StarView, Force> from;
  final int rounds;

  /// Defenders to expect.
  final int guess;

  /// To win, in percent.
  final int chance;

  Force get force => from.values.fold(Force.none, (sum, f) => sum + f);
}

/// The best attacks of a player, at most [most] and one for each target. Those
/// that will probably fail are left out: a language model takes what it is
/// offered.
List<AttackOption> attackOptions(PlayerView view, {int most = 12}) =>
    _Turn(view, Tactic.balanced)._options().take(most).toList();

/// Carries out attacks chosen from [attackOptions] and leaves everything but
/// further attacks to the computer player.
List<Command> commandsWith(
  PlayerView view,
  Tactic tactic,
  List<AttackOption> attacks,
) => _Turn(view, tactic)._runWith(attacks);

class _Turn {
  _Turn(this.view, this.tactic);

  PlayerView view;
  final Tactic tactic;
  final commands = <Command>[];

  /// Stars that have sent or been given something to do in this round.
  final _busy = <int>{};

  List<Command> _run() {
    if (view.winner != null || !view.alive[view.player]) return commands;
    _talk();
    _attack();
    _expand();
    _moveUp();
    _produce();
    return commands;
  }

  List<Command> _runWith(List<AttackOption> attacks) {
    if (view.winner != null || !view.alive[view.player]) return commands;
    _talk();
    for (final attack in attacks) {
      for (final MapEntry(key: star, value: force) in attack.from.entries) {
        // It may have sent its ships to another chosen target.
        if (!_busy.contains(star.id)) _send(star, attack.target, force);
      }
    }
    _moveUp();
    _produce();
    return commands;
  }

  List<AttackOption> _options() {
    final options = <(double, AttackOption)>[];
    for (final target in view.stars.values) {
      if (_isFriend(target) || _coming(target.id) > 0) continue;
      (double, AttackOption)? best;
      for (var rounds = 1; rounds <= tactic.attackReach; rounds++) {
        final from = {
          for (final s in view.ownStars)
            if (!_spare(s).isEmpty && s.travelTo(target, _spare(s)) == rounds)
              s: _spare(s),
        };
        if (from.isEmpty) continue;
        final all = from.values.fold(Force.none, (sum, f) => sum + f);
        final guess = _strength(target, rounds).ceil();
        final needed =
            guess * _defense * tactic.neutralOdds +
            _tollOf(target, all.bombers);
        final part = min(1, (needed * tactic.most + 10) / all.total).toDouble();
        final sent = {
          for (final MapEntry(:key, :value) in from.entries)
            key: value.part(part),
        };
        final force = sent.values.fold(Force.none, (sum, f) => sum + f);
        final chance = winChance(
          force,
          Force(fighters: guess),
          batteries: target.batteries,
          morale: force.fighters > 0 ? moraleAfter(rounds) : 100,
          defense: view.config.balance.defense,
        );
        final value = target.rate * chance / rounds;
        if (chance >= 50 && (best == null || value > best.$1)) {
          best = (
            value,
            AttackOption(
              target,
              sent,
              rounds: rounds,
              guess: guess,
              chance: chance,
            ),
          );
        }
      }
      if (best != null) options.add(best);
    }
    options.sort((a, b) {
      final better = b.$1.compareTo(a.$1);
      return better != 0 ? better : a.$2.target.id.compareTo(b.$2.target.id);
    });
    return [for (final (_, option) in options) option];
  }

  void _give(Command command) {
    if (view.check(command) != null) return;
    view = view.after(command);
    commands.add(command);
  }

  bool _isEnemy(StarView s) => s.owner != null && !_isFriend(s);
  bool _isFriend(StarView s) =>
      s.owner != null && (s.owner == view.player || s.owner == view.partner);

  /// Looks for a partner against somebody stronger, and leaves one who has
  /// become too strong or is the only neighbour.
  void _talk() {
    if (!view.config.pacts || view.alive.length < 3) return;
    final rates = List.filled(view.alive.length, 0);
    for (final s in view.stars.values) {
      if (s.owner case final owner?) rates[owner] += s.rate;
    }
    final own = rates[view.player];
    int strongestBut(int partner) => [
      for (final (p, rate) in rates.indexed)
        if (p != view.player && p != partner) rate,
    ].reduce(max);

    if (view.partner case final partner?) {
      final other = strongestBut(partner);
      if (other == 0 || rates[partner] > own * tactic.trust * 1.4) {
        _give(const EndPact());
      }
      return;
    }
    bool suits(int p) =>
        rates[p] <= own * tactic.trust &&
        strongestBut(p) > 0 &&
        strongestBut(p) >= rates[p];
    for (final offer in view.offers) {
      if (offer.to != view.player) continue;
      final p = offer.from;
      _give(suits(p) ? OfferPact(p, vision: offer.vision) : RevokeOffer(p));
    }
    // Asks only now and then, so that nobody is pestered.
    if (tactic.trust == 0 ||
        view.round < 10 ||
        (view.round + view.player * 3) % 12 != 0 ||
        view.offers.isNotEmpty) {
      return;
    }
    for (final (p, rate) in rates.indexed) {
      if (p != view.player &&
          rate > 0 &&
          suits(p) &&
          strongestBut(p) > own * 1.2) {
        _give(OfferPact(p, vision: true));
        return;
      }
    }
  }

  static bool _near(StarView a, StarView b) =>
      a.distanceSquared(b) <= Rules.sight * Rules.sight;

  bool _sees(StarView star, bool Function(StarView) what) => view.stars.values
      .any((o) => o.id != star.id && _near(star, o) && what(o));

  bool _atFront(StarView star) => _sees(star, _isEnemy);
  bool _atBorder(StarView star) => _sees(star, (o) => !_isFriend(o));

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

  /// Fighters lost to the batteries that [bombers] do not destroy.
  int _tollOf(StarView star, [int bombers = 0]) =>
      max(0, star.batteries - bombers ~/ Rules.bombersPerBattery) *
      Rules.batteryKills;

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
              _tollOf(
                target,
                from.fold(0, (sum, s) => sum + _spare(s).bombers),
              );
          if (ships == 0 || ships < needed) continue;
          final value = target.rate / (needed + 5) / rounds;
          if (best == null || value > best.value) {
            best = _Plan(
              target,
              from,
              value,
              min(1, (needed * tactic.most + 10) / ships),
            );
          }
        }
      }
      if (best == null) return;
      for (final s in best.from) {
        _send(s, best.target, _spare(s).part(best.part));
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
          (o) => _isEnemy(o) && o.batteries >= tactic.siegeFrom,
        );
        final wanted = star.force!.bombers < tactic.bombers && fortress
            ? Production.bombers
            : star.batteries < tactic.batteries &&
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
  _Plan(this.target, this.from, this.value, this.part);

  final StarView target;
  final List<StarView> from;
  final double value;

  /// Of the ships that could go.
  final double part;
}

extension on Force {
  Force part(double part) => Force(
    fighters: (fighters * part).ceil(),
    bombers: (bombers * part).ceil(),
  );
}
