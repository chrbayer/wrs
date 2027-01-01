import 'dart:convert';

import 'package:test/test.dart';
import 'package:wrs_ai/wrs_ai.dart';
import 'package:wrs_core/wrs_core.dart';

void main() {
  test('gives only possible commands and always the same ones', () {
    for (var seed = 0; seed < 6; seed++) {
      final config = GameConfig(seed: seed, players: 2 + seed % 3);
      var state = newGame(config);
      while (state.winner == null && state.round < 80) {
        final all = <List<Command>>[];
        for (var p = 0; p < config.players; p++) {
          var view = viewFor(state, p);
          final tactic =
              Character.values[(seed + p) % Character.values.length].tactic;
          final commands = computerCommands(view, tactic);
          expect(
            jsonEncode([
              for (final c in computerCommands(view, tactic)) c.toJson(),
            ]),
            jsonEncode([for (final c in commands) c.toJson()]),
          );
          for (final c in commands) {
            expect(view.check(c), isNull);
            view = view.after(c);
          }
          all.add(commands);
        }
        state = resolveRound(state, all).state;
      }
    }
  });

  test('games come to an end', () {
    var decided = 0;
    for (var seed = 0; seed < 20; seed++) {
      final end = playMatch(
        GameConfig(seed: seed, players: 2, size: GalaxySize.small),
      );
      if (end.winner != null) decided++;
    }
    expect(decided, greaterThanOrEqualTo(18));
  });

  test('games come to an end even if everybody sees everything', () {
    var decided = 0;
    for (var seed = 0; seed < 20; seed++) {
      final end = playMatch(
        GameConfig(seed: seed, players: 2, size: GalaxySize.large, fog: false),
      );
      if (end.winner != null) decided++;
    }
    expect(decided, greaterThanOrEqualTo(18));
  });

  test('beats somebody who does nothing', () {
    for (var seed = 0; seed < 12; seed++) {
      final tactic = Character.values[seed % Character.values.length].tactic;
      var state = newGame(GameConfig(seed: seed));
      while (state.winner == null && state.round < 300) {
        state = resolveRound(state, [
          const [],
          computerCommands(viewFor(state, 1), tactic),
        ]).state;
      }
      expect(state.winner, 1, reason: 'seed $seed');
    }
  });

  test('computers finish games with the basic rules', () {
    for (var seed = 1; seed <= 6; seed++) {
      var state = newGame(
        GameConfig(
          seed: seed,
          players: 2 + seed % 3,
          victory: Victory.dominance75,
          fog: seed.isEven,
          rules: RuleSet.basic,
        ),
      );
      while (state.winner == null && state.round < 400) {
        final orders = [
          for (var p = 0; p < state.players; p++)
            computerCommands(
              viewFor(state, p),
              Character.values[(seed + p) % Character.values.length].tactic,
            ),
        ];
        state = resolveRound(state, orders).state;
      }
      expect(state.winner, isNotNull, reason: 'seed $seed');
      expect(
        state.stars.any((s) => s.batteries > 0 || s.force.bombers > 0),
        isFalse,
      );
    }
  });
}
