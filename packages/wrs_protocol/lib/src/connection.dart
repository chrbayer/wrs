import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:wrs_core/wrs_core.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'messages.dart';

/// A lasting connection to one game. Reconnects by itself and repeats orders
/// that may have got lost.
class GameConnection {
  GameConnection(
    this.server,
    this.ticket, {
    this.retryAfter = const Duration(seconds: 1),
    this.pingEvery = const Duration(seconds: 20),
    this.answerWithin = const Duration(seconds: 10),
  }) {
    unawaited(_connect());
  }

  final Uri server;
  final String ticket;

  /// Doubles with every failure, up to 30 times.
  final Duration retryAfter;
  final Duration pingEvery;
  final Duration answerWithin;

  final _messages = StreamController<ServerMessage>.broadcast(sync: true);
  final _changes = StreamController<void>.broadcast(sync: true);

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _incoming;
  bool _online = false;
  bool _closed = false;
  ServerError? _error;
  int _failures = 0;
  Timer? _retry;
  Timer? _ping;
  Timer? _silence;

  /// The last orders, until the server has them. Only these count, so older
  /// ones never have to be repeated.
  OrdersMessage? _open;
  int _nr = 0;

  Stream<ServerMessage> get messages => _messages.stream;

  /// Fires when [online] or [error] changes.
  Stream<void> get changes => _changes.stream;

  bool get online => _online;

  /// Set if the server refused the connection. It stays closed until [retry].
  ServerError? get error => _error;

  /// Whether the server may not know the last orders yet.
  bool get isSending => _open != null;

  /// Tells the server everything the player has ordered in [round] so far, and
  /// whether that is all. Repeated until it has arrived.
  void send(int round, List<Command> commands, {required bool done}) {
    final message = _open = OrdersMessage(++_nr, round, commands, done: done);
    if (_online) _write(message);
  }

  /// Lets the computer play until [back] is called. False without a
  /// connection.
  bool leave() {
    if (_online) _write(const LeaveMessage());
    return _online;
  }

  /// Takes over from the computer again.
  void back() {
    if (_online) _write(const BackMessage());
  }

  /// Connects at once, for example after the app returned to the foreground.
  void retry() {
    if (_closed || _online) return;
    _error = null;
    _failures = 0;
    unawaited(_connect());
    _changes.add(null);
  }

  /// Checks right now whether the connection is still alive.
  void check() {
    if (_online) {
      _sendPing();
    } else if (_error == null) {
      retry();
    }
  }

  Future<void> close() async {
    _closed = true;
    _drop();
    await _messages.close();
    await _changes.close();
  }

  Future<void> _connect() async {
    _drop();
    final address = server.resolve('api/play');
    final channel = WebSocketChannel.connect(
      address.replace(scheme: address.isScheme('https') ? 'wss' : 'ws'),
    );
    _channel = channel;
    _expectAnswer();
    _incoming = channel.stream.listen(
      (data) => _received(channel, data),
      onError: (Object _) => _lost(channel),
      onDone: () => _lost(channel),
      cancelOnError: true,
    );
    try {
      await channel.ready;
    } on Object {
      return _lost(channel);
    }
    if (_channel == channel) _write(Hello(ticket));
  }

  void _received(WebSocketChannel from, dynamic data) {
    if (from != _channel) return;
    final ServerMessage message;
    try {
      message = ServerMessage.fromJson(
        jsonDecode(data as String) as Map<String, dynamic>,
      );
    } on Object {
      return _stop(ServerError.version);
    }
    _silence?.cancel();
    _ping?.cancel();
    _ping = Timer(pingEvery, _sendPing);
    if (message is ErrorMessage) return _stop(message.error);
    if (!_online) {
      _online = true;
      _failures = 0;
      _changes.add(null);
      if (_closed) return;
      if (_open case final open?) _write(open);
    }
    if (message case ReceivedMessage(:final nr)) {
      if (nr != _open?.nr) return;
      _open = null;
      return _changes.add(null);
    }
    if (message is! PongMessage) _messages.add(message);
  }

  void _write(ClientMessage message) =>
      _channel?.sink.add(jsonEncode(message.toJson()));

  void _sendPing() {
    _write(const PingMessage());
    _expectAnswer();
  }

  void _expectAnswer() {
    final channel = _channel;
    _silence?.cancel();
    _silence = Timer(answerWithin, () => _lost(channel));
  }

  void _lost(WebSocketChannel? channel) {
    if (_closed || channel != _channel) return;
    _drop();
    final wait = retryAfter * min(30, 1 << min(_failures++, 5));
    _retry = Timer(wait, _connect);
    _changes.add(null);
  }

  void _stop(ServerError error) {
    _drop();
    _error = error;
    _changes.add(null);
  }

  void _drop() {
    _retry?.cancel();
    _ping?.cancel();
    _silence?.cancel();
    unawaited(_incoming?.cancel());
    _incoming = null;
    final channel = _channel;
    _channel = null;
    // Fails if the connection never came up, which does not matter here.
    unawaited(channel?.sink.close().catchError((_) {}));
    _online = false;
  }
}
