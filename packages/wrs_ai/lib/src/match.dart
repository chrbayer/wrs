import 'package:wrs_core/wrs_core.dart';

import 'computer_player.dart';

/// Lets computers play against each other until somebody wins, at most up to
/// [maxRounds].
GameState playMatch(
  GameConfig config, {
  List<Tactic>? tactics,
  int maxRounds = 300,
}) {
  var state = newGame(config);
  while (state.winner == null && state.round < maxRounds) {
    state = resolveRound(state, [
      for (var p = 0; p < config.players; p++)
        computerCommands(viewFor(state, p), tactics?[p] ?? Tactic.balanced),
    ]).state;
  }
  return state;
}
