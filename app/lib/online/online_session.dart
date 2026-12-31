import 'dart:async';

import 'package:wrs_core/wrs_core.dart';
import 'package:wrs_protocol/client.dart';

import '../session/game_session.dart';

/// A game on a server. Before the start there is only [info].
class OnlineSession extends GameSession {
  OnlineSession(this._connection) {
    _connection.messages.listen(_received);
    _connection.changes.listen((_) => notifyListeners());
  }

  final GameConnection _connection;
  GameInfo? _info;
  StateMessage? _state;
  DateTime? _deadline;
  bool _done = false;

  Uri get server => _connection.server;
  String get ticket => _connection.ticket;

  bool get hasInfo => _info != null;
  bool get hasStarted => _state != null;
  GameInfo get info => _info!;
  SeatInfo get me => info.me;

  bool get online => _connection.online;
  ServerError? get error => _connection.error;

  /// Until the round is played in any case, if there is a limit.
  Duration? get timeLeft {
    final left = _deadline?.difference(DateTime.now());
    return left != null && left.isNegative ? Duration.zero : left;
  }

  void _received(ServerMessage message) {
    final first = _info == null;
    switch (message) {
      case InfoMessage():
        _info = message.info;
      case StateMessage():
        final isNew = _state?.view.round != message.view.round;
        _info = message.info;
        _state = message;
        if (isNew) _done = false;
        // Otherwise the server does not know the latest plan yet.
        if (isNew || !_connection.isSending) {
          begin(message.view, message.commands);
        }
      case _:
        return;
    }
    if (!_connection.isSending) _done = me.ready && !me.away && !info.isOut;
    _deadline = switch (info.remainingSeconds) {
      null => null,
      final s => DateTime.now().add(Duration(seconds: s)),
    };
    // Whoever has missed something shows by opening the game that they are
    // there again. A break ends only when they say so.
    if (first && me.missed > 0) takeOver();
    notifyListeners();
  }

  /// Plays again instead of the computer.
  void takeOver() => _connection.back();

  /// Leaves the game to the computer until [takeOver].
  void handOver() => _connection.leave();

  void retry() => _connection.retry();

  /// To be called when the app returns to the foreground.
  void check() => _connection.check();

  /// Those the round still waits for.
  List<int> get missing => [
    for (final (i, s) in info.seats.indexed)
      if (!s.ready && i != info.seat) i,
  ];

  /// What the player may not have read yet about the others.
  List<Notice> get notices => _state!.notices;

  @override
  PlayerView get beginning => _state!.view;
  @override
  List<GameEvent> get report => _state!.report;
  @override
  Players get players => Players(
    info.seat,
    [
      for (final s in info.seats)
        s.kind == SeatKind.human ? Seat.human : Seat.balanced,
    ],
    names: [for (final s in info.seats) s.name],
  );
  @override
  bool get waits => false;
  @override
  void takeOverDevice() {}
  @override
  bool get isBusy => false;
  @override
  bool get isReady => _done || me.away;

  @override
  void planned() {
    _connection.send(view.round, commands, done: _done);
    super.planned();
  }

  /// The round is played once the others have finished as well.
  @override
  Future<void> endRound() async {
    if (!canPlan) return;
    _done = true;
    planned();
  }

  /// Changes the plan after all, as long as others have not finished.
  void reopen() {
    if (!_done || isOver) return;
    _done = false;
    planned();
  }

  @override
  void dispose() {
    unawaited(_connection.close());
    super.dispose();
  }
}
