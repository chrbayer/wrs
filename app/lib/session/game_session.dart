import 'package:flutter/foundation.dart';
import 'package:wrs_ai/wrs_ai.dart';
import 'package:wrs_core/wrs_core.dart';

/// A running game as the interface sees it, no matter where it is played.
/// Shows only what the [view] owner may know.
abstract class GameSession extends ChangeNotifier {
  /// What the player knows, together with the commands given so far.
  PlayerView get view;

  /// The commands of this round, which can still be taken back.
  List<Command> get commands;

  /// What happened in the last round.
  List<GameEvent> get report;

  /// Whether the game is over for the player.
  bool get isOver => view.winner != null || !view.alive[view.player];

  /// Returns null if the command was accepted.
  Violation? give(Command command);

  /// Takes back one of the [commands].
  void takeBack(Command command);

  Future<void> endRound();
}

/// A game on this device: one human against computers.
class LocalSession extends GameSession {
  LocalSession({required this.id, required this._state}) {
    _view = viewFor(_state, human);
  }

  LocalSession.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      _state = GameState.fromJson(j['state'] as Map<String, dynamic>),
      _report = [
        for (final e in j['report'] as List)
          GameEvent.fromJson(e as Map<String, dynamic>),
      ] {
    _plan([
      for (final c in j['commands'] as List)
        Command.fromJson(c as Map<String, dynamic>),
    ]);
  }

  static const human = 0;

  final String id;
  GameState _state;
  late PlayerView _view;
  List<Command> _commands = [];
  List<GameEvent> _report = [];

  @override
  PlayerView get view => _view;
  @override
  List<Command> get commands => List.unmodifiable(_commands);
  @override
  List<GameEvent> get report => _report;

  Map<String, dynamic> toJson() => {
    'id': id,
    'state': _state.toJson(),
    'commands': [for (final c in _commands) c.toJson()],
    'report': [for (final e in _report) e.toJson()],
  };

  @override
  Violation? give(Command command) {
    final violation = _view.check(command);
    if (violation != null) return violation;
    // Only the last choice for a star counts.
    final replaced = _commands.where(
      (c) => switch ((c, command)) {
        (SetProduction(star: final a), SetProduction(star: final b)) => a == b,
        (SetTransfer(star: final a), SetTransfer(star: final b)) => a == b,
        _ => false,
      },
    );
    if (replaced.isEmpty) {
      _commands.add(command);
      _view = _view.after(command);
    } else {
      final old = replaced.toSet();
      _plan([
        for (final c in _commands)
          if (!old.contains(c)) c,
        command,
      ]);
    }
    notifyListeners();
    return null;
  }

  @override
  void takeBack(Command command) {
    _plan([
      for (final c in _commands)
        if (!identical(c, command)) c,
    ]);
    notifyListeners();
  }

  /// Starts the round again with these commands.
  void _plan(List<Command> commands) {
    _view = viewFor(_state, human);
    _commands = [];
    for (final c in commands) {
      if (_view.check(c) != null) continue;
      _commands.add(c);
      _view = _view.after(c);
    }
  }

  @override
  Future<void> endRound() async {
    if (isOver) return;
    final result = resolveRound(_state, [
      _commands,
      for (var p = 1; p < _state.players; p++)
        computerCommands(viewFor(_state, p)),
    ]);
    _state = result.state;
    _report = result.events[human];
    _plan(const []);
    notifyListeners();
  }
}
