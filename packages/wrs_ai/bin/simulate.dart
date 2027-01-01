import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:wrs_ai/wrs_ai.dart';
import 'package:wrs_core/wrs_core.dart';

/// Plays many games between computers and says how they went.
///
///     dart run wrs_ai:simulate games=400 players=4 size=medium
///         victory=conquest rounds=300 seed=1 vary=attackOdds:1.3
///
/// With `vary`, one player has the changed number, or several after commas.
/// With `as=rush,economy`, the players have these characters in turn, and
/// `vary` then changes the first of them. The places move on from game to game
/// over the same map, so no place has an advantage.
Future<void> main(List<String> args) async {
  final options = {
    'games': '400',
    'players': '4',
    'size': 'medium',
    'victory': 'conquest',
    'rounds': '300',
    'seed': '1',
    'fog': 'true',
    'balance': 'standard',
    'uprisings': 'true',
    'pacts': 'true',
    'rules': 'standard',
    'vary': '',
    'as': 'balanced',
  };
  for (final arg in args) {
    final [name, ...value] = arg.split('=');
    if (!options.containsKey(name) || value.length != 1) {
      stderr.writeln('Unknown: $arg. Possible: ${options.keys.join(', ')}');
      exitCode = 64;
      return;
    }
    options[name] = value.single;
  }
  final games = int.parse(options['games']!);
  final players = int.parse(options['players']!);
  final maxRounds = int.parse(options['rounds']!);
  final seed = int.parse(options['seed']!);
  final size = GalaxySize.values.byName(options['size']!);
  final victory = Victory.values.byName(options['victory']!);
  final fog = bool.parse(options['fog']!);
  final uprisings = bool.parse(options['uprisings']!);
  final pacts = bool.parse(options['pacts']!);
  final rules = RuleSet.values.byName(options['rules']!);
  final balance = Balance.values.byName(options['balance']!);
  final names = options['as']!.split(',');
  final tactics = [
    for (var p = 0; p < players; p++)
      Character.values.byName(names[p % names.length]).tactic,
  ];
  if (options['vary']! case final vary when vary.isNotEmpty) {
    tactics[0] = _varied(tactics[0], vary);
  }
  final compares = names.length > 1 || options['vary']!.isNotEmpty;

  final workers = max(1, Platform.numberOfProcessors ~/ 2);
  final watch = Stopwatch()..start();
  final parts = await Future.wait([
    for (var w = 0; w < workers; w++)
      Isolate.run(
        () => [
          for (var g = w; g < games; g += workers)
            _play(
              GameConfig(
                seed: seed + (compares ? g ~/ players : g),
                players: players,
                size: size,
                victory: victory,
                fog: fog,
                balance: balance,
                uprisings: uprisings,
                pacts: pacts,
                rules: rules,
              ),
              g % players,
              tactics,
              maxRounds,
            ),
        ],
      ),
  ]);
  final results = parts.expand((p) => p).toList();
  final won = results.where((r) => r.winner != null).toList();
  final rounds = [for (final r in won) r.rounds]..sort();
  String share(int n, int of) => of == 0
      ? '-'
      : '${(100 * n / of).toStringAsFixed(1)} % '
            '(+- ${(196 * sqrt(n / of * (1 - n / of) / of)).toStringAsFixed(1)})';
  print('$games games, $players players, ${watch.elapsed.inSeconds} s');
  print('decided: ${share(won.length, games)}');
  if (won.isNotEmpty) {
    print(
      'rounds: median ${rounds[rounds.length ~/ 2]}, '
      'shortest ${rounds.first}, longest ${rounds.last}',
    );
  }
  for (var p = 0; p < players; p++) {
    final wins = won.where((r) => r.winner == p).length;
    print('place ${p + 1}: ${share(wins, won.length)}');
  }
  if (!compares) return;
  int wins(int i) =>
      won.where((r) => (r.winner! - r.shift) % players == i).length;
  if (names.length > 1) {
    for (var i = 0; i < players; i++) {
      print('${names[i % names.length]}: ${share(wins(i), won.length)}');
    }
  }
  if (options['vary']!.isNotEmpty) {
    print('${options['vary']}: ${share(wins(0), won.length)}');
  }
}

typedef _Result = ({int? winner, int rounds, int shift});

_Result _play(
  GameConfig config,
  int shift,
  List<Tactic> tactics,
  int maxRounds,
) {
  final end = playMatch(
    config,
    maxRounds: maxRounds,
    tactics: [
      for (var p = 0; p < config.players; p++)
        tactics[(p - shift) % tactics.length],
    ],
  );
  return (winner: end.winner, rounds: end.round, shift: shift);
}

Tactic _varied(Tactic tactic, String text) {
  for (final part in text.split(',')) {
    final [name, value] = part.split(':');
    tactic = tactic.change(name, num.parse(value));
  }
  return tactic;
}
