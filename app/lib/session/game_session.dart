import 'package:flutter/foundation.dart';
import 'package:wrs_ai/wrs_ai.dart';
import 'package:wrs_core/wrs_core.dart';

import 'advisor.dart';

/// Who plays a place. The names are part of saved games.
enum Seat {
  human(null),
  balanced(Character.balanced),
  rush(Character.rush),
  fortress(Character.fortress),
  economy(Character.economy),

  /// A computer that asks a language model.
  model(null);

  const Seat(this.character);

  /// Of a computer player without a language model.
  final Character? character;
}

/// Who is who for the texts.
class Players {
  const Players(this.me, this.seats, {this.names});

  final int me;
  final List<Seat> seats;

  /// Of an online game, in which everybody has their own device. Those of
  /// computers are empty.
  final List<String>? names;

  bool get _alone => seats.where((s) => s == Seat.human).length == 1;

  /// Whether the player is called "you".
  bool isMe(int player) => player == me && (names != null || _alone);

  /// Counts humans and computers apart, both from 1.
  int numberOf(int player) => seats
      .take(player + 1)
      .where((s) => (s == Seat.human) == (seats[player] == Seat.human))
      .length;
}

/// A running game as the interface sees it, no matter where it is played.
/// Shows only what the [view] owner may know.
abstract class GameSession extends ChangeNotifier {
  late PlayerView _view;
  List<Command> _commands = [];

  /// What the player knows, together with the commands given so far.
  PlayerView get view => _view;

  /// The commands of this round, which can still be taken back.
  List<Command> get commands => List.unmodifiable(_commands);

  /// What happened in the last round.
  List<GameEvent> get report;

  Players get players;

  /// Whether the device has to be passed on to the player of the [view]
  /// before anything may be shown.
  bool get waits;

  /// The player of the [view] is there.
  void takeOverDevice();

  /// Whether the game is over for everybody at this device.
  bool get isOver => view.winner != null || !view.alive[view.player];

  /// Whether the player has finished the round, but others have not.
  bool get isReady => false;

  /// Whether commands can be given and taken back now.
  bool get canPlan => !isOver && !isBusy && !isReady;

  /// Returns null if the command was accepted.
  Violation? give(Command command) {
    if (!canPlan) return Violation.gameOver;
    final violation = _view.check(command);
    if (violation != null) return violation;
    // Only the last choice for a star counts.
    final replaced = _commands.where(
      (c) => switch ((c, command)) {
        (SetProduction(star: final a), SetProduction(star: final b)) => a == b,
        (SetTransfer(star: final a), SetTransfer(star: final b)) => a == b,
        (OfferPact(to: final a), OfferPact(to: final b)) => a == b,
        _ => false,
      },
    );
    if (replaced.isEmpty) {
      _commands.add(command);
      _view = _view.after(command);
    } else {
      final old = replaced.toSet();
      begin(beginning, [
        for (final c in _commands)
          if (!old.contains(c)) c,
        command,
      ]);
    }
    planned();
    return null;
  }

  /// Takes back one of the [commands].
  void takeBack(Command command) {
    if (!canPlan) return;
    begin(beginning, [
      for (final c in _commands)
        if (!identical(c, command)) c,
    ]);
    planned();
  }

  /// What the player knew when the round began.
  @protected
  PlayerView get beginning;

  /// Starts the round (again) with these commands.
  @protected
  void begin(PlayerView view, List<Command> commands) {
    _view = view;
    _commands = [];
    for (final c in commands) {
      if (_view.check(c) != null) continue;
      _commands.add(c);
      _view = _view.after(c);
    }
  }

  /// The player has changed the [commands].
  @protected
  void planned() => notifyListeners();

  /// Whether the round is being played. Nothing can be changed until then.
  bool get isBusy;

  Future<void> endRound();
}

/// A game on this device: humans who take turns, and computers.
class LocalSession extends GameSession {
  LocalSession({required this.id, required this._state, required this.seats})
    : assert(seats.length == _state.players),
      _reports = [for (final _ in seats) []] {
    _current = _next(-1)!;
    _waits = _shared;
    begin(beginning, const []);
  }

  LocalSession.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      _state = GameState.fromJson(j['state'] as Map<String, dynamic>),
      seats = [
        for (final s in j['seats'] as List) Seat.values.byName(s as String),
      ],
      _current = j['current'] as int,
      _reports = [
        for (final r in j['reports'] as List)
          [
            for (final e in r as List)
              GameEvent.fromJson(e as Map<String, dynamic>),
          ],
      ] {
    for (final MapEntry(:key, :value)
        in (j['given'] as Map<String, dynamic>).entries) {
      _given[int.parse(key)] = _commandsFrom(value);
    }
    // Nobody knows who has opened the game.
    _waits = _shared && _state.winner == null;
    begin(beginning, _commandsFrom(j['commands']));
  }

  static List<Command> _commandsFrom(Object? list) => [
    for (final c in list! as List) Command.fromJson(c as Map<String, dynamic>),
  ];

  final String id;
  final List<Seat> seats;
  GameState _state;

  /// The human whose turn it is.
  late int _current;
  late bool _waits;

  /// What the humans before the current one have ordered in this round.
  final Map<int, List<Command>> _given = {};
  List<List<GameEvent>> _reports;

  /// The next human after [player] who is still in the game.
  int? _next(int player) {
    for (var p = player + 1; p < seats.length; p++) {
      if (seats[p] == Seat.human && _state.alive[p]) return p;
    }
    return null;
  }

  /// Whether more than one human is left.
  bool get _shared => switch (_next(-1)) {
    final first? => _next(first) != null,
    null => false,
  };

  @override
  PlayerView get beginning => viewFor(_state, _current);
  @override
  Players get players => Players(_current, seats);
  @override
  List<GameEvent> get report => _reports[_current];
  @override
  bool get waits => _waits;

  @override
  void takeOverDevice() {
    _waits = false;
    notifyListeners();
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'state': _state.toJson(),
    'seats': [for (final s in seats) s.name],
    'current': _current,
    'given': {
      for (final MapEntry(:key, :value) in _given.entries)
        '$key': [for (final c in value) c.toJson()],
    },
    'commands': [for (final c in _commands) c.toJson()],
    'reports': [
      for (final r in _reports) [for (final e in r) e.toJson()],
    ],
  };

  Advisor? _advisor;

  /// What the language models have chosen for this round, or null if they
  /// have failed. They think while the humans do.
  final _advice = <int, Future<List<Command>?>>{};
  Future<void> _lastQuestion = Future.value();
  bool _busy = false, _disposed = false;

  static const _patience = Duration(seconds: 60);

  /// Whether a language model has not answered in the last round, so that the
  /// computer player had to decide.
  bool modelFailed = false;

  @override
  bool get isBusy => _busy;

  /// Whom to ask for the places of language models.
  void useAdvisor(Advisor advisor) {
    _advisor?.close();
    _advisor = advisor;
    _consult();
  }

  void _consult() {
    _advice.clear();
    final advisor = _advisor;
    if (advisor == null || isOver) return;
    for (final (p, seat) in seats.indexed) {
      if (seat != Seat.model || !_state.alive[p]) continue;
      final turn = AdvisedTurn(viewFor(_state, p));
      // One after another, as most servers can only do one at a time.
      final answer = _lastQuestion.then((_) async {
        if (_disposed) return null;
        try {
          return turn.commands(await advisor.ask(turn).timeout(_patience));
        } on Object {
          return null;
        }
      });
      _advice[p] = answer;
      _lastQuestion = answer;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _advisor?.close();
    super.dispose();
  }

  /// Ends the turn of the current player, and the round after the last one.
  @override
  Future<void> endRound() async {
    if (isOver || _waits || _busy) return;
    _given[_current] = _commands;
    if (_next(_current) case final next?) {
      _current = next;
      _waits = true;
    } else {
      final advised = <int, List<Command>>{};
      modelFailed = false;
      if (seats.contains(Seat.model)) {
        _busy = true;
        notifyListeners();
        for (final (p, seat) in seats.indexed) {
          if (seat != Seat.model || !_state.alive[p]) continue;
          final commands = await _advice[p];
          if (commands == null) modelFailed = true;
          advised[p] = commands ?? computerCommands(viewFor(_state, p));
        }
        _busy = false;
        // The game has been left in the meantime.
        if (_disposed) return;
      }
      final result = resolveRound(_state, [
        for (final (p, seat) in seats.indexed)
          switch (seat.character) {
            final character? => computerCommands(
              viewFor(_state, p),
              character.tactic,
            ),
            null => advised[p] ?? _given[p] ?? const [],
          },
      ]);
      _state = result.state;
      _reports = result.events;
      _given.clear();
      // If no human is left, the last one watches the end.
      _current = _next(-1) ?? _current;
      _waits = _shared && _state.winner == null;
      _consult();
    }
    begin(beginning, const []);
    notifyListeners();
  }
}
