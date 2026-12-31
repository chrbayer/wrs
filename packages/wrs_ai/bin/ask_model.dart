import 'dart:convert';
import 'dart:io';

import 'package:wrs_ai/wrs_ai.dart';
import 'package:wrs_core/wrs_core.dart';

/// Lets a language model play against computers, as the app does.
///
///     dart run wrs_ai:ask_model url=http://localhost:8001 games=2 players=2
///         rounds=60 seed=1 show=3
///
/// Shows the first questions and answers with `show`.
Future<void> main(List<String> args) async {
  final options = {
    'url': 'http://localhost:8001',
    'model': '',
    'games': '2',
    'players': '2',
    'rounds': '60',
    'seed': '1',
    'show': '0',
  };
  for (final arg in args) {
    final at = arg.indexOf('=');
    if (at < 0 || !options.containsKey(arg.substring(0, at))) {
      stderr.writeln('Unknown: $arg. Possible: ${options.keys.join(', ')}');
      exitCode = 64;
      return;
    }
    options[arg.substring(0, at)] = arg.substring(at + 1);
  }
  int number(String name) => int.parse(options[name]!);
  final client = HttpClient();
  var asked = 0, failed = 0, attacks = 0;
  final watch = Stopwatch();
  for (var g = 0; g < number('games'); g++) {
    final place = g % number('players');
    var state = newGame(
      GameConfig(
        seed: number('seed') + g ~/ number('players'),
        players: number('players'),
        size: GalaxySize.small,
      ),
    );
    while (state.winner == null &&
        state.alive[place] &&
        state.round < number('rounds')) {
      final turn = AdvisedTurn(viewFor(state, place));
      var commands = computerCommands(turn.view);
      asked++;
      watch.start();
      try {
        final answer = await _ask(client, options, turn);
        if (asked <= number('show')) print('${turn.question}\n-> $answer\n');
        commands = turn.commands(answer);
        attacks += commands.whereType<SendFleet>().length;
      } on Exception catch (e) {
        failed++;
        print('failed: $e');
      }
      watch.stop();
      state = resolveRound(state, [
        for (var p = 0; p < state.players; p++)
          p == place ? commands : computerCommands(viewFor(state, p)),
      ]).state;
    }
    final tally = state.history.last;
    print(
      'game ${g + 1}: round ${state.round}, model is player $place, winner '
      '${state.winner}, rates ${[for (final t in tally) t.rate]}',
    );
  }
  print(
    '$asked questions, $failed failed, $attacks fleets, '
    '${watch.elapsedMilliseconds ~/ (asked == 0 ? 1 : asked)} ms each',
  );
  client.close();
}

Future<String> _ask(
  HttpClient client,
  Map<String, String> options,
  AdvisedTurn turn,
) async {
  final request = await client.postUrl(
    Uri.parse('${options['url']}/v1/chat/completions'),
  );
  request.headers.contentType = ContentType.json;
  request.add(utf8.encode(jsonEncode(turn.request(model: options['model']!))));
  final response = await request.close();
  final body = await utf8.decodeStream(response);
  if (response.statusCode != 200) throw HttpException(body);
  return AdvisedTurn.answerIn(body);
}
