import 'dart:async';
import 'dart:isolate';
import 'dart:math';

import 'package:wrs_ai/wrs_ai.dart';
import 'package:wrs_core/wrs_core.dart';
import 'package:wrs_protocol/wrs_protocol.dart';

import 'seat.dart';
import 'store.dart';

/// An open connection of a player.
abstract class Client {
  void send(ServerMessage message);

  /// Sends the reason and closes the connection.
  void refuse(ServerError error);
}

/// One game in memory. Everything that changes it runs one after another.
class Room {
  Room(this._store, this._game, {this.onWake})
    : _clients = List.filled(_game.seats.length, null);

  final Store _store;
  final GameRecord _game;
  final List<Client?> _clients;

  /// Called with the seats of players who have to know something, even if
  /// their app is closed.
  final void Function(int seat)? onWake;
  final _random = Random.secure();
  Future<void> _last = Future.value();
  int _waiting = 0;

  /// Whether nobody would notice if the room was dropped from memory.
  bool get isIdle => _waiting == 0 && _clients.every((c) => c == null);

  List<Seat> get _seats => _game.seats;
  GameState? get _state => _game.state;

  Future<T> _run<T>(FutureOr<T> Function() action) {
    _waiting++;
    final result = _last.then((_) => action());
    _last = result.then((_) {}, onError: (_) {});
    return result.whenComplete(() => _waiting--);
  }

  // ------------------------------------------------------------- Information

  bool _lives(int seat) => _state?.alive[seat] ?? true;

  GameInfo infoFor(int seat) {
    final state = _state;
    return GameInfo(
      status: _game.status,
      seat: seat,
      seats: [
        for (final (i, s) in _seats.indexed)
          SeatInfo(
            name: s.name,
            kind: s.kind.shown,
            connected: _clients[i] != null,
            away: s.away,
            ready: s.done || s.away || !s.isHuman || !_lives(i),
            missed: s.missed,
          ),
      ],
      code: _game.code,
      config: _game.request.config,
      limitSeconds: _game.request.limitSeconds,
      round: state?.round ?? 0,
      winner: state?.winner,
      isOut: !_lives(seat),
      remainingSeconds: switch (_game.deadline) {
        null => null,
        final d => max(0, d.difference(DateTime.now()).inSeconds),
      },
    );
  }

  void _sendInfo() {
    for (final (i, client) in _clients.indexed) {
      client?.send(InfoMessage(infoFor(i)));
    }
  }

  void _sendState(int seat) {
    final client = _clients[seat];
    if (client == null) return;
    client.send(
      StateMessage(
        info: infoFor(seat),
        view: viewFor(_state!, seat),
        report: _seats[seat].report,
        notices: _seats[seat].notices,
        commands: _seats[seat].orders,
      ),
    );
  }

  void _sendStates() {
    for (var i = 0; i < _seats.length; i++) {
      _sendState(i);
    }
  }

  void _notice(NoticeKind kind, int seat) {
    for (final s in _seats) {
      if (s.isHuman) s.notices.add(Notice(kind, seat));
    }
  }

  // ------------------------------------------------------------- Connections

  Future<void> enter(int seat, Client client) => _run(() {
    _clients[seat]?.refuse(ServerError.replaced);
    _clients[seat] = client;
    if (_state != null) _sendState(seat);
    _sendInfo();
  });

  Future<void> exit(int seat, Client client) => _run(() {
    if (_clients[seat] != client) return;
    _clients[seat] = null;
    _sendInfo();
  });

  // ------------------------------------------------------------------- Lobby

  /// Whoever comes [fromList] only gets a seat meant for everybody. Those who
  /// were invited get one of these only if all others are taken.
  Future<ServerError?> join(
    String name,
    String ticket, {
    bool fromList = false,
  }) => _run(() async {
    if (_game.status != GameStatus.lobby) return ServerError.tooLate;
    var seat = fromList
        ? -1
        : _seats.indexWhere((s) => s.kind == SeatKind.open);
    if (seat < 0) seat = _seats.indexWhere((s) => s.kind == SeatKind.forAll);
    if (seat < 0) return ServerError.tooLate;
    _seats[seat]
      ..kind = SeatKind.human
      ..name = name;
    // If this was the last one, all are told about the start instead.
    final wake = {if (!_isFull) 0};
    _store.save(_game, tickets: {seat: ticket}, wake: wake);
    _sendInfo();
    wake.forEach(_wake);
    if (_isFull) await _start();
    return null;
  });

  void _wake(int seat) => onWake?.call(seat);

  bool get _isFull => !_seats.any((s) => s.kind.isFree);

  Future<ServerError?> start(int seat) => _run(() async {
    if (seat != 0) return ServerError.notAllowed;
    if (_game.status != GameStatus.lobby) return ServerError.tooLate;
    await _start();
    return null;
  });

  /// More than could ever be tried out to find the whole map.
  int get _seed =>
      _random.nextInt(1 << 20) * 0x100000000 + _random.nextInt(1 << 32);

  Future<void> _start() async {
    final kinds = [
      for (final c in Character.suited(_game.request.config.rules)) c.name,
    ];
    for (final s in _seats) {
      if (s.kind.isFree || s.kind == SeatKind.computer) {
        s.kind = SeatKind.values.byName(kinds[_random.nextInt(kinds.length)]);
      }
    }
    _game
      ..state = newGame(_game.request.config.withSeed(_seed))
      ..status = GameStatus.running
      ..code = null
      ..listing = null;
    await _advance(newRound: true);
  }

  Future<ServerError?> leave(int seat) => _run(() {
    if (_game.status != GameStatus.lobby) return ServerError.tooLate;
    if (seat == 0) {
      delete();
      return null;
    }
    _store.removeTicket(_game.id, seat);
    // Free for the same people as before.
    _seats[seat] = Seat('', _game.request.others[seat - 1]);
    _store.save(_game);
    _clients[seat]?.refuse(ServerError.unknownTicket);
    _clients[seat] = null;
    _sendInfo();
    return null;
  });

  void delete() {
    _store.delete(_game.id);
    for (final c in _clients) {
      c?.refuse(ServerError.unknownTicket);
    }
    _clients.fillRange(0, _clients.length, null);
  }

  /// The creator hands out [ticket] for a player who lost theirs. Everyone
  /// is told, as this would also be a way to take over a seat.
  Future<ServerError?> replaceTicket(int by, int seat, String ticket) =>
      _run(() {
        if (by != 0) return ServerError.notAllowed;
        if (seat <= 0 || seat >= _seats.length || !_seats[seat].isHuman) {
          return ServerError.badRequest;
        }
        _store.setTicket(_game.id, seat, ticket);
        _notice(NoticeKind.newTicket, seat);
        _store.save(_game);
        _clients[seat]?.refuse(ServerError.unknownTicket);
        _clients[seat] = null;
        _state == null ? _sendInfo() : _sendStates();
        return null;
      });

  // -------------------------------------------------------------------- Play

  /// Stores what a player wants to do. Whether it is possible is checked when
  /// the round is played; the app has done so already.
  Future<void> orders(int seat, Client client, OrdersMessage message) =>
      _run(() async {
        // Those from a connection that has been replaced no longer count.
        if (_clients[seat] != client) return;
        final s = _seats[seat];
        // Too late for this round: the player already gets the next one.
        final counts =
            _game.status == GameStatus.running &&
            message.round == _state!.round &&
            _lives(seat);
        if (counts) {
          final before = (s.done, s.away);
          _return(seat);
          s.order(message.commands, done: message.done);
          _store.save(_game);
          if ((s.done, s.away) != before) _sendInfo();
        }
        client.send(ReceivedMessage(message.nr));
        if (counts) await _advance(changed: false);
      });

  /// The computer shall play for the player from now on.
  Future<void> away(int seat, Client client) => _run(() async {
    if (_clients[seat] != client) return;
    final s = _seats[seat];
    if (_game.status != GameStatus.running || s.away || !_lives(seat)) return;
    s
      ..away = true
      ..missed = 0;
    _notice(NoticeKind.away, seat);
    await _advance();
  });

  /// The player is there again and wants to play themselves.
  Future<void> back(int seat, Client client) => _run(() async {
    if (_clients[seat] != client) return;
    final s = _seats[seat];
    if (_game.status != GameStatus.running || (!s.away && s.missed == 0)) {
      return;
    }
    _return(seat);
    await _advance();
  });

  void _return(int seat) {
    final s = _seats[seat]..missed = 0;
    if (!s.away) return;
    s.away = false;
    _notice(NoticeKind.returned, seat);
  }

  /// Humans who still take part themselves.
  List<int> get _present => [
    for (final (i, s) in _seats.indexed)
      if (s.isHuman && !s.away && _lives(i)) i,
  ];

  /// Plays the round if its time is up. What has been ordered so far counts.
  Future<void> checkDeadline() => _run(() async {
    final deadline = _game.deadline;
    if (deadline == null || deadline.isAfter(DateTime.now())) return;
    await _play(
      late: [
        for (final p in _present)
          if (!_seats[p].done) p,
      ],
    );
    await _advance(newRound: true);
  });

  /// After a restart: gives players some time.
  Future<void> resume(Duration grace) => _run(() async {
    if (_game.status == GameStatus.lobby) {
      // The server went down between the last player and the start.
      if (_isFull) await _start();
      return;
    }
    final limit = _game.request.limitSeconds;
    if (_game.deadline case final deadline? when limit != null) {
      final least = DateTime.now().add(
        Duration(seconds: min(limit, grace.inSeconds)),
      );
      if (deadline.isBefore(least)) _game.deadline = least;
    }
    await _advance();
  });

  /// Plays the round once nobody has to be waited for. Without any human
  /// present the game rests, as nobody would watch it. With [changed], the
  /// players are told in any case. With a [newRound], all who take part are
  /// woken.
  Future<void> _advance({bool changed = true, bool newRound = false}) async {
    var present = _present;
    if (_state!.winner == null &&
        present.isNotEmpty &&
        present.every((p) => _seats[p].done)) {
      await _play();
      present = _present;
      changed = newRound = true;
    }
    if (_state!.winner != null ||
        !_seats.indexed.any((s) => s.$2.isHuman && _lives(s.$1))) {
      _game
        ..status = GameStatus.finished
        ..deadline = null;
    } else if (present.isEmpty) {
      _game.deadline = null;
    } else if (_game.request.limitSeconds case final limit?) {
      _game.deadline ??= DateTime.now().add(Duration(seconds: limit));
    }
    if (!changed) return;
    final wake = {
      if (newRound && _game.status == GameStatus.running) ...present,
    };
    _store.save(_game, wake: wake);
    _sendStates();
    wake.forEach(_wake);
  }

  /// [late] are those who had not finished in time.
  Future<void> _play({List<int> late = const []}) async {
    final before = _state!;
    final result = await _resolve(before, [
      for (final s in _seats)
        (
          character: s.isHuman && !s.away ? null : s.character,
          orders: s.orders,
          isHuman: s.isHuman,
        ),
    ]);
    _game
      ..state = result.state
      ..deadline = null;
    for (final (p, s) in _seats.indexed) {
      if (!s.isHuman) continue;
      // Whoever only watches has nothing to catch up on.
      if (!before.alive[p]) s.skipReport();
      s.next(result.events[p]);
    }
    for (final p in late) {
      final s = _seats[p]..missed += 1;
      _notice(NoticeKind.missedRound, p);
      if (s.missed >= maxMissed) {
        s.away = true;
        _notice(NoticeKind.away, p);
      }
    }
  }

  // Static, so that nothing but the task is sent to the other isolate.
  static Future<RoundResult> _resolve(GameState state, List<_Plan> plans) =>
      Isolate.run(
        () => resolveRound(state, [
          for (final (p, plan) in plans.indexed)
            if (plan.character case final character?)
              [
                for (final c in computerCommands(
                  viewFor(state, p),
                  character.tactic,
                ))
                  // Nobody promises anything for a human who is just away.
                  if (!plan.isHuman ||
                      c is! OfferPact && c is! RevokeOffer && c is! EndPact)
                    c,
              ]
            else
              plan.orders,
        ]),
      );
}

typedef _Plan = ({
  /// Null if a human decides.
  Character? character,
  List<Command> orders,
  bool isHuman,
});
