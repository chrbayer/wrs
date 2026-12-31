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

  group('a model', () {
    AdvisedTurn turn() {
      var state = newGame(const GameConfig(seed: 3, players: 3));
      for (var i = 0; i < 12; i++) {
        state = resolveRound(state, [
          for (var p = 0; p < 3; p++) computerCommands(viewFor(state, p)),
        ]).state;
      }
      return AdvisedTurn(viewFor(state, 0));
    }

    test('chooses from possible attacks', () {
      final t = turn();
      expect(t.options, isNotEmpty);
      for (var n = 1; n <= t.options.length; n++) {
        expect(t.question, contains('\n$n. ${t.options[n - 1].target.name}'));
      }
      final commands = t.commands(
        '<think>{hm}</think> {"thought": "", "stance": "rush", '
        '"attacks": [1, 1, 99, -4]}',
      );
      final target = t.options.first.target.id;
      final sent = commands.whereType<SendFleet>().where((c) => c.to == target);
      expect(sent.length, t.options.first.from.length);
      var view = t.view;
      for (final c in commands) {
        expect(view.check(c), isNull);
        view = view.after(c);
      }
    });

    test('is not obeyed if it talks nonsense', () {
      for (final answer in [
        '',
        'attack!',
        '{}',
        '{"stance": "crazy", "attacks": []}',
        '{"stance": "rush", "attacks": "all"}',
        '{"stance": "rush"',
        '[1]',
      ]) {
        expect(() => turn().commands(answer), throwsFormatException);
      }
      expect(() => AdvisedTurn.answerIn('{"error": 1}'), throwsFormatException);
    });

    test('never learns what is hidden', () {
      final t = turn();
      for (final s in t.view.stars.values) {
        if (s.owner != null && s.owner != 0) expect(s.production, isNull);
      }
      expect(jsonEncode(t.request()), isNot(contains('seed')));
    });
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
}
