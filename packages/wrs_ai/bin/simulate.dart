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
/// With `vary`, one player has the changed number. The place moves on from
/// game to game over the same map, so no place has an advantage.
Future<void> main(List<String> args) async {
  final options = {
    'games': '400',
    'players': '4',
    'size': 'medium',
    'victory': 'conquest',
    'rounds': '300',
    'seed': '1',
    'fog': 'true',
    'vary': '',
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
  final varied = options['vary']!.isEmpty ? null : _varied(options['vary']!);

  final workers = max(1, Platform.numberOfProcessors ~/ 2);
  final watch = Stopwatch()..start();
  final parts = await Future.wait([
    for (var w = 0; w < workers; w++)
      Isolate.run(
        () => [
          for (var g = w; g < games; g += workers)
            _play(
              GameConfig(
                seed: seed + (varied == null ? g : g ~/ players),
                players: players,
                size: size,
                victory: victory,
                fog: fog,
              ),
              g % players,
              varied,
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
  if (varied != null) {
    final wins = won.where((r) => r.winner == r.varied).length;
    print('${options['vary']}: ${share(wins, won.length)}');
  }
}

typedef _Result = ({int? winner, int rounds, int varied});

_Result _play(GameConfig config, int place, Tactic? varied, int maxRounds) {
  final end = playMatch(
    config,
    maxRounds: maxRounds,
    tactics: [
      for (var p = 0; p < config.players; p++)
        varied != null && p == place ? varied : Tactic.balanced,
    ],
  );
  return (winner: end.winner, rounds: end.round, varied: place);
}

Tactic _varied(String text) {
  final [name, value] = text.split(':');
  int whole() => int.parse(value);
  return switch (name) {
    'reserve' => Tactic(reserve: whole()),
    'outpostReserve' => Tactic(outpostReserve: whole()),
    'neutralOdds' => Tactic(neutralOdds: double.parse(value)),
    'attackOdds' => Tactic(attackOdds: double.parse(value)),
    'stockForUpgrade' => Tactic(stockForUpgrade: whole()),
    'attackReach' => Tactic(attackReach: whole()),
    _ => throw ArgumentError.value(name, 'vary'),
  };
}
