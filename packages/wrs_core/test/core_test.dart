import 'dart:convert';

import 'package:test/test.dart';
import 'package:wrs_core/wrs_core.dart';

/// Stars in a row, 200 apart, so each sees only its neighbours and is two
/// rounds away from them.
GameState row(
  List<(int?, int)> stars, {
  int players = 2,
  int rate = 3,
  Victory victory = Victory.conquest,
  bool fog = true,
  List<Fleet> fleets = const [],
  int seed = 1,
  Map<int, int> batteries = const {},
  Balance balance = Balance.standard,
}) {
  final list = [
    for (final (i, (owner, ships)) in stars.indexed)
      Star(
        id: i,
        name: 'S$i',
        x: i * 200,
        y: 0,
        rate: rate,
        owner: owner,
        batteries: batteries[i] ?? 0,
        force: Force(fighters: ships),
      ),
  ];
  final memory = [for (var p = 0; p < players; p++) <int, Sighting>{}];
  for (final (p, m) in memory.indexed) {
    look(list, {p}, p, 1, m);
  }
  return GameState(
    config: GameConfig(
      seed: seed,
      players: players,
      victory: victory,
      fog: fog,
      balance: balance,
    ),
    round: 1,
    stars: list,
    fleets: fleets,
    memory: memory,
    alive: List.filled(players, true),
    history: const [],
    rng: Rng(seed),
    deeds: List.filled(players, const Deeds()),
  );
}

Fleet landing(
  int owner,
  int to,
  int ships, {
  int bombers = 0,
  int rounds = 2,
}) => Fleet(
  owner: owner,
  from: 0,
  to: to,
  force: Force(fighters: ships, bombers: bombers),
  departed: 2 - rounds,
  arrives: 2,
);

SendFleet send(int from, int to, int ships) =>
    SendFleet(from, to, Force(fighters: ships));

GameState play(
  GameState state, [
  List<Command> a = const [],
  List<Command> b = const [],
]) => resolveRound(state, [
  a,
  b,
  for (var i = 2; i < state.players; i++) [],
]).state;

void main() {
  group('map', () {
    test('the same seed gives the same map', () {
      const config = GameConfig(seed: 7, players: 4);
      expect(
        jsonEncode(newGame(config).toJson()),
        jsonEncode(newGame(config).toJson()),
      );
    });

    test('keeps to its rules for all sizes and numbers of players', () {
      for (final size in GalaxySize.values) {
        for (var players = 2; players <= 4; players++) {
          for (var seed = 0; seed < 10; seed++) {
            final state = newGame(
              GameConfig(seed: seed, players: players, size: size),
            );
            final stars = state.stars;
            expect(stars.length, greaterThan(players * 3));
            expect(stars.map((s) => s.name).toSet(), hasLength(stars.length));
            for (final a in stars) {
              final distances = [
                for (final b in stars)
                  if (a != b)
                    (a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y),
              ];
              expect(distances.every((d) => d >= 120 * 120), isTrue);
              expect(distances.any((d) => d <= 250 * 250), isTrue);
              if (a.owner == null) {
                expect(a.rate, inInclusiveRange(1, 5));
                expect(a.force.total, inInclusiveRange(a.rate * 2, a.rate * 5));
              }
            }
            final homes = stars.where((s) => s.owner != null).toList();
            expect(homes.map((s) => s.owner).toSet(), hasLength(players));
            expect(homes.every((s) => s.rate == 3), isTrue);
            expect(
              homes.fold(0, (sum, s) => sum + s.force.total),
              30 * players,
            );
          }
        }
      }
    });
  });

  group('production', () {
    test('only owned stars build', () {
      final next = play(row([(0, 5), (null, 5), (1, 5)]));
      expect([for (final s in next.stars) s.force.total], [8, 5, 8]);
    });

    test('an upgrade takes as many rounds as the rate and then stops', () {
      var state = row([(0, 5), (null, 5), (1, 5)]);
      state = play(state, [const SetProduction(0, Production.upgrade)]);
      state = play(state);
      expect(state.stars[0].rate, 3);
      final result = resolveRound(state, [[], []]);
      state = result.state;
      expect(state.stars[0].rate, 4);
      expect(state.stars[0].force.total, 5);
      expect(state.stars[0].production, Production.fighters);
      expect(result.events[0].single, isA<Upgraded>());
      expect(result.events[1], isEmpty);
    });

    test('a poor star goes on until its rate is 3', () {
      var state = row([(0, 5), (1, 5)], rate: 1);
      state = play(state, [const SetProduction(0, Production.upgrade)]);
      expect(state.stars[0].rate, 2);
      expect(state.stars[0].production, Production.upgrade);
      state = play(play(state));
      expect(state.stars[0].rate, 3);
      expect(state.stars[0].production, Production.fighters);
    });

    test('there is nothing beyond the highest rate', () {
      expect(
        viewFor(
          row([(0, 5), (1, 5)], rate: 8),
          0,
        ).check(const SetProduction(0, Production.upgrade)),
        Violation.fullyUpgraded,
      );
    });
  });

  group('fleets', () {
    test('need a round per 150, at least one', () {
      expect(travelTime(1, 0), 1);
      expect(travelTime(150, 0), 1);
      expect(travelTime(151, 0), 2);
      expect(travelTime(300, 400), 4);
    });

    test('leave at once and arrive after their time', () {
      var state = play(row([(0, 9), (0, 0), (1, 5)]), [send(0, 1, 4)]);
      expect(state.stars[0].force.total, 9 - 4 + 3);
      expect(state.fleets, hasLength(1));
      state = play(state);
      expect(state.fleets, isEmpty);
      expect(state.stars[1].force.total, 2 * 3 + 4);
    });

    test('commands that are not possible are left out', () {
      final state = row([(0, 9), (null, 5), (null, 5), (1, 5)]);
      final view = viewFor(state, 0);
      expect(view.check(send(0, 3, 1)), Violation.unknownStar);
      expect(view.check(send(1, 0, 1)), Violation.notYourStar);
      expect(view.check(send(0, 0, 1)), Violation.sameStar);
      expect(view.check(send(0, 1, 0)), Violation.noShips);
      expect(view.check(send(0, 1, 10)), Violation.notEnoughShips);
      expect(view.check(send(0, 1, -1)), Violation.notEnoughShips);
      // The second one would need ships that are gone already.
      final next = play(state, [send(0, 1, 6), send(0, 1, 6), send(3, 1, 1)]);
      expect(next.fleets, hasLength(1));
      expect(next.stars[0].force.total, 9 - 6 + 3);
      expect(next.stars[3].force.total, 5 + 3);
    });
  });

  group('transfers', () {
    GameState chain({int keep = 0, int target = 1}) => play(
      row([(0, 10), (0, 0), (null, 90), (1, 5)]),
      [SetTransfer(0, Transfer(target, keep: keep))],
    );

    test('send everything above the garrison in every round', () {
      var state = chain(keep: 4);
      expect(state.stars[0].force.fighters, 4 + 3);
      expect(state.fleets.single.force, const Force(fighters: 6));
      state = play(state);
      expect(state.stars[0].force.fighters, 4 + 3);
      expect(state.fleets.single.force, const Force(fighters: 3));
      expect(state.stars[1].force.fighters, 6 + 2 * 3);
    });

    test('come after all other commands', () {
      final state = play(chain(), [
        send(0, 2, 2),
        const SetTransfer(0, Transfer(1)),
      ]);
      expect(state.fleets.map((f) => (f.to, f.force.fighters)), [
        (2, 2),
        (1, 1),
      ]);
    });

    test('send bombers apart, so that fighters are not slowed down', () {
      final state = row([(0, 10), (0, 0), (1, 5)]);
      state.stars[0] = state.stars[0].copyWith(
        force: const Force(fighters: 10, bombers: 4),
      );
      final after = play(state, [const SetTransfer(0, Transfer(1, keep: 10))]);
      expect(after.fleets.single.force, const Force(bombers: 4));
    });

    test('go only to own stars and end on command', () {
      final view = viewFor(chain(), 0);
      expect(view.stars[0]!.transfer!.to, 1);
      expect(
        view.check(const SetTransfer(0, Transfer(2))),
        Violation.notYourStar,
      );
      expect(view.check(const SetTransfer(0, Transfer(0))), Violation.sameStar);
      // Would send ships that do not exist.
      expect(
        view.check(const SetTransfer(0, Transfer(1, keep: -1))),
        Violation.notEnoughShips,
      );
      final state = play(chain(), [const SetTransfer(0, null)]);
      expect(state.stars[0].transfer, isNull);
      expect(state.stars[0].force.fighters, 6);
    });

    test('pause while the target is lost and end with the star itself', () {
      final list = chain().toJson();
      GameState lose(int star) => GameState.fromJson({
        ...list,
        'fleets': [
          Fleet(
            owner: 1,
            from: 3,
            to: star,
            force: const Force(fighters: 90),
            departed: 1,
            arrives: 3,
          ).toJson(),
        ],
      });
      var state = play(lose(1));
      expect(state.stars[1].owner, 1);
      final before = state.fleets.length;
      state = play(state);
      expect(state.stars[0].transfer, isNotNull);
      expect(state.fleets.length, lessThanOrEqualTo(before));
      state = play(lose(0));
      expect(state.stars[0].owner, 1);
      expect(state.stars[0].transfer, isNull);
    });

    test('are a secret, even without fog', () {
      final open = GameState.fromJson({
        ...chain().toJson(),
        'config': {...chain().config.toJson(), 'fog': false},
      });
      expect(viewFor(open, 1).stars[0]!.transfer, isNull);
    });
  });

  group('pacts', () {
    /// Three players; both offer, so 0 and 1 are partners in round 2.
    GameState allied(List<(int?, int)> stars, {bool vision = true}) {
      final state = resolveRound(row(stars, players: 3), [
        [OfferPact(1, vision: vision)],
        [const OfferPact(0, vision: true)],
        [],
      ]).state;
      expect(state.pacts, hasLength(1));
      expect(state.offers, isEmpty);
      return state;
    }

    GameState withFleets(GameState state, List<Fleet> fleets) =>
        GameState.fromJson({
          ...state.toJson(),
          'fleets': [for (final f in fleets) f.toJson()],
        });

    Fleet arriving(int owner, int from, int to, int ships) => Fleet(
      owner: owner,
      from: from,
      to: to,
      force: Force(fighters: ships),
      departed: 1,
      arrives: 3,
    );

    const line = [(0, 10), (1, 10), (2, 10), (0, 10)];

    test('need the wish of both, who learn about it', () {
      final first = resolveRound(row(line, players: 3), [
        [const OfferPact(1, vision: true)],
        [],
        [],
      ]);
      expect(first.state.pacts, isEmpty);
      expect((first.events[1].single as PactNews).change, PactChange.offered);
      expect(first.events[2], isEmpty);
      expect(viewFor(first.state, 2).offers, isEmpty);
      final second = resolveRound(first.state, [
        [],
        [const OfferPact(0, vision: false)],
        [],
      ]);
      expect(second.state.pacts.single.vision, isFalse);
      expect((second.events[0].single as PactNews).change, PactChange.made);
      expect(viewFor(second.state, 0).partner, 1);
      expect(viewFor(second.state, 2).pact, isNull);
    });

    test('are turned down or run out', () {
      final offered = play(row(line, players: 3), [
        const OfferPact(1, vision: true),
      ]);
      final no = resolveRound(offered, [
        [],
        [const RevokeOffer(0)],
        [],
      ]);
      expect(no.state.offers, isEmpty);
      expect((no.events[0].single as PactNews).change, PactChange.turnedDown);
      var state = offered;
      for (var i = 0; i < Rules.offerRounds; i++) {
        expect(state.offers, hasLength(1));
        state = play(state);
      }
      expect(state.offers, isEmpty);
    });

    test('are not possible for two, twice or if switched off', () {
      Violation? offer(GameState s, [int to = 1]) =>
          viewFor(s, 0).check(OfferPact(to, vision: true));
      expect(offer(row(line, players: 3)), isNull);
      expect(offer(row(line, players: 3), 0), Violation.noPact);
      expect(offer(row([(0, 5), (1, 5)])), Violation.noPact);
      expect(offer(allied(line), 2), Violation.noPact);
      final off = row(line, players: 3).toJson();
      off['config'] = {
        ...off['config'] as Map<String, dynamic>,
        'pacts': false,
      };
      expect(offer(GameState.fromJson(off)), Violation.noPact);
    });

    test('share the sight only if both want it', () {
      final view = viewFor(allied(line), 0);
      expect(view.stars[1]!.force, const Force(fighters: 13));
      expect(view.stars[1]!.production, isNull);
      expect(viewFor(allied(line, vision: false), 0).stars[1]!.force, isNull);
      // Star 2 is next to that of the partner only.
      final far = [(0, 10), (1, 10), (2, 10), (null, 5)];
      expect(viewFor(allied(far), 0).stars.keys, contains(2));
      expect(
        viewFor(allied(far, vision: false), 0).stars.keys,
        isNot(contains(2)),
      );
    });

    test('ships sent to the partner are a present', () {
      final result = resolveRound(allied(line), [
        [send(0, 1, 5)],
        [],
        [],
      ]);
      expect(result.state.fleets.single.owner, 1);
      expect((result.events[1].single as Gift).force.fighters, 5);
      final state = play(play(result.state));
      expect(state.stars[1].owner, 1);
      expect(state.stars[1].force.fighters, 10 + 4 * 3 + 5);
    });

    test('ships that wanted to attack turn back', () {
      final result = resolveRound(
        withFleets(allied(line), [arriving(0, 0, 1, 40)]),
        [[], [], []],
      );
      expect(result.state.stars[1].owner, 1);
      final back = result.state.fleets.single;
      expect((back.from, back.to, back.arrives), (1, 0, 5));
      expect(result.events[0].single, isA<TurnedBack>());
      expect(result.events[1], isEmpty);
    });

    test('partners attack together, the stronger one gets the star', () {
      final result = resolveRound(
        withFleets(allied(line), [
          arriving(0, 3, 2, 30),
          arriving(1, 1, 2, 60),
        ]),
        [[], [], []],
      );
      expect(result.state.stars[2].owner, 1);
      final stage = result.events[0].whereType<Battle>().single.stages.single;
      expect((stage.attacker, stage.helper), (1, 0));
      expect(stage.attackers.fighters, 90);
      final left = stage.attackersLeft.fighters;
      final back = result.state.fleets.single;
      expect((back.owner, back.to), (0, 3));
      expect(back.force.fighters, left ~/ 3);
      expect(result.state.stars[2].force.fighters, left - left ~/ 3);
    });

    test('end some rounds after notice, but the sight ends at once', () {
      var state = play(allied(line), [const EndPact()]);
      expect(viewFor(state, 0).stars[1]!.force, isNull);
      expect(viewFor(state, 1).stars[0]!.force, isNotNull);
      expect(viewFor(state, 0).check(const EndPact()), Violation.noPact);
      for (var i = 0; i < Rules.noticeRounds; i++) {
        expect(viewFor(state, 0).partner, 1);
        state = play(state);
      }
      expect(state.pacts, isEmpty);
    });

    test('do not outlive the last other player', () {
      final state = allied([(0, 10), (1, 10), (2, 1), (0, 10)]);
      final result = resolveRound(withFleets(state, [arriving(0, 3, 2, 90)]), [
        [],
        [],
        [],
      ]);
      expect(result.state.alive[2], isFalse);
      expect(result.state.pacts.single.ends, 3 + Rules.noticeRounds);
      expect(result.state.winner, isNull);
    });
  });

  group('battle', () {
    test('a much stronger attacker takes the star, which suffers', () {
      final state = row([(0, 5), (1, 3), (1, 5)], fleets: [landing(0, 1, 100)]);
      final result = resolveRound(state, [[], []]);
      final star = result.state.stars[1];
      expect(star.owner, 0);
      expect(star.rate, 2);
      final battle = result.events[0].single as Battle;
      expect(battle.stages.single.defenders.total, 6);
      expect(star.force, battle.stages.single.attackersLeft);
      expect(result.events[1].single, isA<Battle>());
    });

    test('a neutral star does not suffer', () {
      final next = play(
        row([(0, 5), (null, 3), (1, 5)], fleets: [landing(0, 1, 100)]),
      );
      expect(next.stars[1].owner, 0);
      expect(next.stars[1].rate, 3);
    });

    test('an empty star is taken without losses', () {
      final next = play(
        row([(0, 5), (null, 0), (1, 5)], fleets: [landing(0, 1, 1)]),
      );
      expect(next.stars[1].owner, 0);
      expect(next.stars[1].force.total, 1);
    });

    test('help arrives before the attack', () {
      final state = row(
        [(0, 5), (1, 0), (1, 5)],
        fleets: [landing(0, 1, 10), landing(1, 1, 200)],
      );
      final result = resolveRound(state, [[], []]);
      expect(result.state.stars[1].owner, 1);
      final stage = (result.events[1].single as Battle).stages.single;
      expect(stage.defenders.total, 203);
    });

    test('fleets of one player fight together, the strongest player first', () {
      final state = row(
        [(0, 5), (null, 1), (1, 5), (2, 5)],
        players: 3,
        fleets: [landing(0, 1, 30), landing(2, 1, 100), landing(0, 1, 30)],
      );
      final result = resolveRound(state, [[], [], []]);
      final stages = (result.events[2].single as Battle).stages;
      expect([for (final s in stages) s.attacker], [2, 0]);
      expect(stages[1].attackers.total, 60);
      // The first battle was none of their business.
      expect((result.events[0].single as Battle).stages, hasLength(1));
      expect(result.events[1], isEmpty);
    });

    test('if nobody is left, the star stays with the defender', () {
      for (var seed = 0; seed < 500; seed++) {
        final rng = Rng(seed);
        final left = fight(
          const Force(fighters: 2),
          const Force(fighters: 1),
          rng,
        );
        if (!left.attackers.isEmpty || !left.defenders.isEmpty) continue;
        final stage = Stage(
          attacker: 0,
          defender: 1,
          attackers: const Force(fighters: 2),
          defenders: const Force(fighters: 1),
          attackersLeft: left.attackers,
          defendersLeft: left.defenders,
        );
        expect(stage.winner, 1);
        return;
      }
      fail('Never happened');
    });
  });

  group('bombers', () {
    test('come in batches every second round', () {
      var state = play(row([(0, 5), (1, 5)]), [
        const SetProduction(0, Production.bombers),
      ]);
      expect(state.stars[0].force, const Force(fighters: 5));
      state = play(state);
      expect(state.stars[0].force, const Force(fighters: 5, bombers: 3));
      state = play(play(state));
      expect(state.stars[0].force.bombers, 6);
    });

    test('slow a fleet down', () {
      final state = row([(0, 5), (0, 5), (1, 5)]);
      final view = viewFor(state, 0);
      final [a, b, ...] = view.stars.values.toList();
      expect(a.travelTo(b), 2);
      expect(a.travelTo(b, const Force(fighters: 5, bombers: 1)), 2);
      expect(travelTime(300, 0), 2);
      expect(travelTime(300, 0, Rules.bomberSpeed), 3);
    });

    test('are hit first and shoot harder', () {
      const mixed = Force(fighters: 10, bombers: 10);
      expect(mixed.attack(), 25);
      expect(mixed.attack(50), 20);
      expect(mixed.defense(150), 27);
      final end = fight(mixed, const Force(fighters: 5), Rng(1)).attackers;
      expect(end.fighters, 10);
      expect(end.bombers, lessThan(10));
    });

    test('harm the production even if they lose, but not only a few', () {
      GameState raid(int bombers, {int? owner = 1}) => play(
        row(
          [(0, 5), (owner, 57), (1, 5)],
          rate: 5,
          fleets: [landing(0, 1, 0, bombers: bombers)],
        ),
      );
      expect(raid(3).stars[1].rate, 5);
      expect(raid(4).stars[1].rate, 4);
      expect(raid(4).stars[1].owner, 1);
      // Three times as many, and the conquest.
      expect(raid(400).stars[1].rate, 1);
      expect(raid(400, owner: null).stars[1].rate, 5);
    });
  });

  group('batteries', () {
    test('cost more and more and stop at two', () {
      var state = play(row([(0, 5), (1, 5)]), [
        const SetProduction(0, Production.battery),
      ]);
      expect(state.stars[0].batteries, 1);
      state = play(play(state));
      expect(state.stars[0].batteries, 2);
      expect(state.stars[0].production, Production.fighters);
      expect(state.stars[0].force.total, 5);
    });

    test('there are five at most', () {
      expect(
        viewFor(
          row([(0, 5), (1, 5)], batteries: {0: 5}),
          0,
        ).check(const SetProduction(0, Production.battery)),
        Violation.fullyFortified,
      );
    });

    test('shoot at fighters first and only half as well at bombers', () {
      Force left(int fighters, int bombers) =>
          bombard(Force(fighters: fighters, bombers: bombers), 4).left;
      expect(left(30, 1), const Force(fighters: 10, bombers: 1));
      expect(left(18, 1), const Force());
      expect(left(6, 5), const Force(bombers: 3));
    });

    test('are destroyed by bombers before they shoot', () {
      const all = Force(fighters: 6, bombers: 4);
      expect(bombard(all, 2), (left: all, batteries: 0));
      expect(bombard(const Force(fighters: 6, bombers: 3), 2), (
        left: const Force(fighters: 1, bombers: 3),
        batteries: 1,
      ));
      expect(bombard(const Force(fighters: 50), 2).batteries, 2);
    });

    test('make bombers worth their price, and only they do', () {
      // A bomber costs as much as two fighters.
      int chance(int fighters, int bombers, int batteries) => winChance(
        Force(fighters: fighters - 2 * bombers, bombers: bombers),
        const Force(fighters: 30),
        batteries: batteries,
      );
      expect(chance(50, 10, 5), greaterThan(chance(50, 0, 5) + 50));
      expect(chance(40, 10, 0), lessThan(chance(40, 0, 0)));
    });

    test('shoot at every attacker, and half of them change hands', () {
      final result = resolveRound(
        row(
          [(0, 5), (1, 0), (2, 5)],
          players: 3,
          batteries: {1: 5},
          fleets: [landing(0, 1, 25), landing(2, 1, 90)],
        ),
        [[], [], []],
      );
      final stages = result.events[1].whereType<Battle>().single.stages;
      // Shot down before the other one could take the star.
      expect(stages[0].attacker, 0);
      expect(stages[0].defender, 1);
      expect(stages[0].attackersLeft.isEmpty, isTrue);
      expect(stages[1].shotDown.total, 25);
      final star = result.state.stars[1];
      expect((star.owner, star.batteries), (2, 2));
    });

    test('are seen from afar, but not the ships', () {
      final star = viewFor(
        row([(0, 5), (1, 90), (1, 5)], batteries: {1: 3}),
        0,
      ).stars[1]!;
      expect((star.batteries, star.force), (3, null));
    });
  });

  group('uprisings', () {
    /// Player 0 holds almost everything; star 1 is not a home.
    GameState strong(int seed, {int ships = 5, int batteries = 0}) => row(
      [(0, 50), (0, ships), (0, ships), (0, ships), (1, 5)],
      seed: seed,
      batteries: {1: batteries, 2: batteries, 3: batteries},
    );

    test('hit only strong players and never the last star', () {
      final view = viewFor(strong(1), 0);
      expect(view.ownStars.map((s) => s.unrest), everyElement(greaterThan(0)));
      expect(viewFor(strong(1), 1).ownStars.single.unrest, 0);
      expect(viewFor(row([(0, 90), (1, 5)]), 0).stars[0]!.unrest, 0);
      expect(viewFor(row([(0, 5), (1, 5)]), 0).stars[0]!.unrest, 0);
    });

    test('never happen where somebody started', () {
      for (var seed = 0; seed < 20; seed++) {
        final state = newGame(GameConfig(seed: seed, players: 3));
        expect(state.stars.where((s) => s.home).map((s) => s.owner).toSet(), {
          0,
          1,
          2,
        });
        final rich = GameState.fromJson({
          ...state.toJson(),
          'stars': [
            for (final s in state.stars)
              s.copyWith(owner: s.owner ?? 0, batteries: 0).toJson(),
          ],
        });
        for (final s in viewFor(rich, 0).ownStars) {
          expect(s.unrest, rich.stars[s.id].home ? 0 : greaterThan(0));
        }
      }
    });

    test('are prevented by batteries', () {
      int of(int batteries) =>
          viewFor(strong(1, batteries: batteries), 0).stars[1]!.unrest;
      expect(of(2), lessThan(of(0)));
      expect(of(5), 0);
    });

    test('free a star or are put down, and then it is quiet', () {
      var freed = 0, put = 0;
      for (var seed = 0; seed < 150; seed++) {
        final state = strong(seed, ships: 4);
        final result = resolveRound(state, [[], []]);
        for (final e in result.events[0].whereType<Uprising>()) {
          final star = result.state.stars[e.star];
          expect(star.calmUntil, 101);
          expect(star.owner, e.free ? isNull : 0);
          expect(star.force, e.left);
          expect(e.rebels.total, 9);
          final view = viewFor(result.state, 0).stars[e.star]!;
          expect(view.force, e.left);
          expect(view.unrest, 0);
          e.free ? freed++ : put++;
        }
        expect(result.events[1].whereType<Uprising>(), isEmpty);
      }
      expect(freed, greaterThan(5));
      expect(put, greaterThan(5));
    });

    test('can be switched off', () {
      final json = strong(1).toJson();
      final state = GameState.fromJson({
        ...json,
        'config': {
          ...json['config'] as Map<String, dynamic>,
          'uprisings': false,
        },
      });
      expect(viewFor(state, 0).stars[1]!.unrest, 0);
    });
  });

  test('fighters get tired on long ways', () {
    expect(
      [for (var r = 1; r < 8; r++) RuleSet.standard.moraleAfter(r)],
      [
        100, 100, 80, 60, 50, 50, 50, //
      ],
    );
    final result = resolveRound(
      row(
        [(0, 5), (1, 40), (1, 5)],
        fleets: [landing(0, 1, 20), landing(0, 1, 20, rounds: 4)],
      ),
      [[], []],
    );
    expect((result.events[0].single as Battle).stages.single.morale, 80);
    const twenty = Force(fighters: 20), thirty = Force(fighters: 30);
    expect(
      winChance(thirty, twenty, morale: 60),
      lessThan(winChance(thirty, twenty)),
    );
  });

  test('the balance decides how good defenders are', () {
    const twenty = Force(fighters: 20), thirty = Force(fighters: 30);
    final chances = [
      for (final b in Balance.values)
        winChance(thirty, twenty, defense: b.defense),
    ];
    expect(chances[0], greaterThan(chances[1]));
    expect(chances[1], greaterThan(chances[2]));
    int losses(Balance balance) {
      final next = play(
        row(
          [(0, 5), (1, 57), (1, 5)],
          balance: balance,
          fleets: [landing(0, 1, 400)],
        ),
      );
      return 400 - next.stars[1].force.total;
    }

    expect(losses(Balance.defensive), greaterThan(losses(Balance.aggressive)));
  });

  test('the chance grows with the attackers', () {
    int against20(int ships) =>
        winChance(Force(fighters: ships), const Force(fighters: 20));
    expect(against20(0), 0);
    expect(against20(5), 1);
    expect(against20(30), inInclusiveRange(89, 98));
    expect(against20(80), 99);
    expect(winChance(const Force(fighters: 1), Force.none), 100);
  });

  group('fog', () {
    test('hides garrisons, far stars, fleets and the seed', () {
      final state = row(
        [(0, 5), (null, 7), (null, 5), (1, 5)],
        fleets: [
          Fleet(
            owner: 1,
            from: 3,
            to: 0,
            force: const Force(fighters: 9),
            departed: 0,
            arrives: 5,
          ),
        ],
      );
      final view = viewFor(state, 0);
      expect(view.stars.keys, [0, 1]);
      expect(view.stars[1]!.force, isNull);
      expect(view.fleets, isEmpty);
      expect(view.blips, isEmpty);
      expect(jsonEncode(view.toJson()), isNot(contains('seed')));
    });

    test('radar shows fleets that come close, but not their way', () {
      Fleet flying(int ships) => Fleet(
        owner: 1,
        from: 3,
        to: 0,
        force: Force(fighters: ships),
        departed: 0,
        arrives: 4,
      );
      // Starts 600 away and does 150 a round.
      List<List<Blip>> seen(int ships) {
        var state = row(
          [(0, 500), (null, 5), (null, 5), (1, 5)],
          fleets: [flying(ships)],
        );
        final blips = [viewFor(state, 0).blips];
        for (var i = 0; i < 2; i++) {
          state = play(state);
          blips.add(viewFor(state, 0).blips);
        }
        return blips;
      }

      final large = seen(40);
      expect(large[0], isEmpty);
      expect(large[1], isEmpty);
      final blip = large[2].single;
      expect((blip.owner, blip.size, blip.x), (1, BlipSize.large, 150));
      expect(blip.before, isNull);
      expect(blip.toJson().keys, ['owner', 'size', 'x', 'y', 'before']);
      // Only just out of reach.
      expect(seen(5)[2], isEmpty);
      expect(seen(10)[2].single.size, BlipSize.medium);
    });

    test('what was counted in a battle is remembered', () {
      final state = play(
        row([(0, 5), (null, 90), (1, 5)], fleets: [landing(0, 1, 10)]),
      );
      final seen = viewFor(state, 0).stars[1]!;
      expect(seen.force, state.stars[1].force);
      expect(seen.counted, 2);
      final later = viewFor(play(state), 0).stars[1]!;
      expect(later.force, state.stars[1].force);
      expect(later.counted, 2);
      expect(viewFor(state, 1).stars[1]!.force, isNull);
    });

    test('a new owner makes the old count worthless', () {
      var state = play(
        row([(0, 5), (null, 40), (1, 5)], fleets: [landing(0, 1, 5)]),
      );
      state = GameState.fromJson({
        ...state.toJson(),
        'fleets': [landing(1, 1, 300).toJson()],
      });
      final seen = viewFor(play(state), 0).stars[1]!;
      expect(seen.owner, 1);
      expect(seen.force, isNull);
    });

    test('a lost outpost leaves only memories', () {
      final state = play(
        row([(0, 5), (0, 0), (null, 5), (1, 5)], fleets: [landing(1, 1, 100)]),
      );
      final view = viewFor(state, 0);
      expect(view.stars[1]!.inSight, isTrue);
      expect(view.stars[2]!.inSight, isFalse);
    });

    test('without it everything is known', () {
      final view = viewFor(
        row([(0, 5), (null, 7), (null, 5), (1, 5)], fog: false),
        0,
      );
      expect(view.stars, hasLength(4));
      expect(view.stars[3]!.force!.total, 5);
      expect(view.stars[3]!.production, isNull);
    });
  });

  group('the end', () {
    test('the last one left wins, whatever the goal is', () {
      for (final victory in Victory.values) {
        final result = resolveRound(
          row(
            [(0, 5), (1, 0), (null, 5), (null, 5), (null, 5), (null, 5)],
            victory: victory,
            fleets: [landing(0, 1, 100)],
          ),
          [[], []],
        );
        expect(result.state.winner, 0);
        expect(result.state.alive, [true, false]);
        expect(result.events[1].last, isA<PlayerOut>());
        expect(() => resolveRound(result.state, [[], []]), throwsStateError);
      }
    });

    test('a fleet on its way keeps a player in the game', () {
      final next = play(
        row(
          [(0, 5), (1, 0), (null, 5)],
          fleets: [
            landing(0, 1, 100),
            Fleet(
              owner: 1,
              from: 1,
              to: 2,
              force: const Force(fighters: 1),
              departed: 1,
              arrives: 4,
            ),
          ],
        ),
      );
      expect(next.alive, [true, true]);
      expect(next.winner, isNull);
    });

    test('dominance needs its share of the whole map', () {
      GameState with60(Victory victory) => play(
        row([(0, 5), (0, 5), (0, 5), (null, 5), (1, 5)], victory: victory),
      );
      expect(with60(Victory.dominance60).winner, 0);
      expect(with60(Victory.dominance75).winner, isNull);
      expect(with60(Victory.conquest).winner, isNull);
    });
  });

  test('a saved game goes on in exactly the same way', () {
    var a = newGame(const GameConfig(seed: 3, players: 3));
    List<List<Command>> orders(GameState s) => [
      for (var p = 0; p < 3; p++)
        [
          for (final star in viewFor(s, p).ownStars)
            if (star.force!.total > 12)
              send(
                star.id,
                viewFor(s, p).stars.keys.firstWhere((i) => i != star.id),
                star.force!.total - 2,
              ),
        ],
    ];
    for (var i = 0; i < 40 && a.winner == null; i++) {
      final b = GameState.fromJson(
        jsonDecode(jsonEncode(a.toJson())) as Map<String, dynamic>,
      );
      final next = resolveRound(a, orders(a));
      final same = resolveRound(b, orders(b));
      expect(jsonEncode(same.state.toJson()), jsonEncode(next.state.toJson()));
      for (final (p, list) in next.events.indexed) {
        for (final e in list) {
          expect(GameEvent.fromJson(e.toJson()).toJson(), e.toJson());
        }
        final view = viewFor(next.state, p);
        expect(PlayerView.fromJson(view.toJson()).toJson(), view.toJson());
      }
      a = next.state;
    }
  });

  group('basic rules', () {
    const config = GameConfig(seed: 1, players: 3, rules: RuleSet.basic);

    test('have no uprisings and no pacts, whatever was asked for', () {
      expect((config.uprisings, config.pacts), (false, false));
      final view = viewFor(newGame(config), 0);
      expect((view.config.uprisings, view.config.pacts), (false, false));
      expect(view.check(const OfferPact(1, vision: false)), Violation.noPact);
    });

    test('know only fighters and upgrades', () {
      final state = newGame(config);
      final view = viewFor(state, 0), home = view.ownStars.first.id;
      for (final production in [Production.bombers, Production.battery]) {
        final command = SetProduction(home, production);
        expect(view.check(command), Violation.notInRules);
        // The engine leaves it out as well.
        final next = resolveRound(state, [
          [command],
          [],
          [],
        ]).state;
        expect(next.stars[home].production, Production.fighters);
      }
      expect(view.check(SetProduction(home, Production.upgrade)), isNull);
    });

    test('have fighters that never get tired', () {
      final json = row(
        [(0, 5), (1, 40), (1, 5)],
        fleets: [landing(0, 1, 20, rounds: 6)],
      ).toJson();
      (json['config'] as Map<String, dynamic>)['rules'] = 'basic';
      final result = resolveRound(GameState.fromJson(json), [[], []]);
      expect((result.events[0].single as Battle).stages.single.morale, 100);
    });
  });

  test('games of version 4 go on with the standard rules', () {
    final json = newGame(const GameConfig(seed: 1)).toJson()..['version'] = 4;
    (json['config'] as Map<String, dynamic>).remove('rules');
    expect(GameState.fromJson(json).config.rules, RuleSet.standard);
    expect(
      () => GameState.fromJson(json..['version'] = 3),
      throwsFormatException,
    );
  });

  group('deeds', () {
    test('count stars taken and lost, and fortresses', () {
      final state = play(
        row(
          [(0, 5), (1, 0), (1, 5), (null, 0)],
          batteries: {1: 5},
          fleets: [landing(0, 1, 60), landing(0, 3, 5)],
        ),
      );
      expect(state.deeds[0].toJson().take(5), [2, 0, 1, 0, 0]);
      expect(state.deeds[1].toJson().take(5), [0, 1, 0, 0, 0]);
      // Everybody knows only their own ones.
      expect(viewFor(state, 1).deeds.toJson().take(5), [0, 1, 0, 0, 0]);
      final again = GameState.fromJson(
        jsonDecode(jsonEncode(state.toJson())) as Map<String, dynamic>,
      );
      expect(again.deeds[0].toJson(), state.deeds[0].toJson());
    });

    test('count uprisings that were put down', () {
      var calmed = 0, lost = 0;
      for (var seed = 0; seed < 40; seed++) {
        final result = resolveRound(
          row([(0, 500), (0, 20), (0, 0), (1, 5)], seed: seed),
          [[], []],
        );
        final risen = result.events[0].whereType<Uprising>();
        final deeds = result.state.deeds[0];
        expect(deeds.calmed, risen.where((e) => !e.free).length);
        expect(deeds.lost, risen.where((e) => e.free).length);
        calmed += deeds.calmed;
        lost += deeds.lost;
      }
      expect(calmed, greaterThan(0));
      expect(lost, greaterThan(0));
    });

    test('count stars taken with the partner for both', () {
      final json = row(
        [(0, 5), (1, 5), (2, 1)],
        players: 3,
        fleets: [landing(0, 2, 20), landing(1, 2, 30)],
      ).toJson()..['pacts'] = [const Pact(0, 1, vision: false).toJson()];
      final state = play(GameState.fromJson(json));
      expect(state.stars[2].owner, 1);
      expect(state.deeds[0].toJson().take(5), [0, 0, 0, 0, 1]);
      expect(state.deeds[1].toJson().take(5), [1, 0, 0, 0, 1]);
    });
  });

  test('battles are counted for both sides, and shared by partners', () {
    final state = play(
      row([(0, 5), (1, 10), (null, 0)], fleets: [landing(0, 1, 60)]),
    );
    final [mine, theirs] = state.deeds;
    expect([mine.attacksWon, mine.attacksLost], [1, 0]);
    expect([theirs.defencesWon, theirs.defencesLost], [0, 1]);
    expect(mine.destroyed, theirs.shipsLost);
    expect(theirs.destroyed, mine.shipsLost);

    final json = row(
      [(0, 5), (1, 5), (2, 40)],
      players: 3,
      fleets: [landing(0, 2, 60), landing(1, 2, 90)],
    ).toJson()..['pacts'] = [const Pact(0, 1, vision: false).toJson()];
    final both = play(GameState.fromJson(json)).deeds;
    expect([both[0].attacksWon, both[1].attacksWon], [1, 1]);
    expect(both[0].destroyed + both[1].destroyed, both[2].shipsLost);
    expect(both[0].shipsLost + both[1].shipsLost, both[2].destroyed);
    expect(both[1].destroyed, greaterThan(both[0].destroyed));
  });

  test('no ship is counted wrong in a whole game', () {
    for (var seed = 1; seed <= 12; seed++) {
      var state = newGame(
        GameConfig(seed: seed, players: 3, size: GalaxySize.small),
      );
      final start = state.history.first;
      final random = Rng(seed);
      while (state.round < 60 && state.winner == null) {
        state = resolveRound(state, [
          for (var p = 0; p < 3; p++)
            [
              for (final s in viewFor(state, p).ownStars)
                if (random.nextInt(3) == 0)
                  SendFleet(s.id, random.nextInt(state.stars.length), s.force!)
                else if (random.nextInt(4) == 0)
                  SetProduction(s.id, Production.values[random.nextInt(4)]),
            ],
        ]).state;
      }
      for (var p = 0; p < 3; p++) {
        final d = state.deeds[p];
        expect(
          start[p].ships + d.built - d.shipsLost,
          state.history.last[p].ships,
          reason: 'seed $seed, player $p',
        );
      }
    }
  });

  test('how the game went is a secret until it is over', () {
    final running = newGame(const GameConfig(seed: 3, players: 3));
    expect(viewFor(running, 0).review, isNull);
    final json = running.toJson();
    final out = GameState.fromJson({
      ...json,
      'alive': [false, true, true],
    });
    expect(viewFor(out, 0).review!.history.keys, [0]);
    expect(viewFor(out, 0).review!.deeds.keys, [0]);
    expect(viewFor(out, 1).review, isNull);
    final over = viewFor(GameState.fromJson({...json, 'winner': 1}), 0);
    expect(over.review!.history.keys, [0, 1, 2]);
    final again = PlayerView.fromJson(
      jsonDecode(jsonEncode(over.toJson())) as Map<String, dynamic>,
    );
    expect(
      jsonEncode(again.review!.toJson()),
      jsonEncode(over.review!.toJson()),
    );
  });

  test('deeds of older games have no battles', () {
    final old = Deeds.fromJson([3, 1, 0, 0, 2]);
    expect([old.taken, old.together, old.built], [3, 2, 0]);
  });

  test('a single player can play on a drawn map', () {
    var state = startOn(
      const GameConfig(seed: 1, players: 1, rules: RuleSet.basic),
      const [
        StartStar('A', 0, 0, rate: 3, ships: 20, owner: 0, home: true),
        StartStar('B', 100, 0, rate: 2, ships: 0),
      ],
    );
    state = resolveRound(state, [
      [const SendFleet(0, 1, Force(fighters: 5))],
    ]).state;
    expect(state.winner, isNull);
    expect(state.stars[1].owner, 0);
  });
}
