import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wrs_app/online/online_store.dart';
import 'package:wrs_core/wrs_core.dart';
import 'package:wrs_protocol/client.dart';

final testServer = Uri.parse('https://play.example.org/');

/// A server with one game, whose player is always the first one. The test
/// decides what the others do.
class FakeServer {
  FakeServer() {
    openApi = (server) => ServerApi(server, client: MockClient(_answer));
    openConnection = (server, ticket) =>
        connection = FakeConnection(this, ticket);
    addTearDown(() {
      openApi = ServerApi.new;
      openConnection = GameConnection.new;
    });
  }

  /// What was asked for, the last one at the end.
  final requests = <(String, Map<String, dynamic>)>[];
  final games = <OpenGame>[];
  FakeConnection? connection;

  GameState? state;
  List<GameEvent> report = [];
  List<Notice> notices = [];
  int? remaining;
  List<SeatInfo> seats = friends;

  static const friends = [
    SeatInfo(name: 'Anna', kind: SeatKind.human, connected: true),
    SeatInfo(name: 'Ben', kind: SeatKind.human, connected: true),
    SeatInfo(name: '', kind: SeatKind.computer, ready: true),
  ];

  static const config = ViewConfig(
    3,
    GalaxySize.medium,
    Victory.dominance75,
    true,
    Balance.standard,
    true,
    true,
    rules: RuleSet.standard,
  );

  GameInfo get info => GameInfo(
    status: state == null ? GameStatus.lobby : GameStatus.running,
    seat: 0,
    seats: seats,
    code: state == null ? 'ABC234' : null,
    config: config,
    limitSeconds: 3600,
    round: state?.round ?? 0,
    remainingSeconds: remaining,
  );

  Future<http.Response> _answer(http.Request request) async {
    final action = request.url.pathSegments.last;
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    requests.add((action, body));
    return http.Response(
      jsonEncode(switch (action) {
        'info' => {'password': false},
        'create' || 'join' || 'joinOpen' => {'ticket': body['ticket']},
        'open' => {
          'games': [for (final g in games) g.toJson()],
        },
        'status' => {
          'games': [for (final _ in body['tickets'] as List) info.toJson()],
        },
        _ => {'ok': true},
      }),
      200,
    );
  }

  void seat(int i, {bool ready = false, bool away = false, int missed = 0}) =>
      seats = [
        for (final (n, s) in seats.indexed)
          n == i
              ? SeatInfo(
                  name: s.name,
                  kind: s.kind,
                  connected: s.connected,
                  ready: ready,
                  away: away,
                  missed: missed,
                )
              : s,
      ];

  void start() {
    state = newGame(config.withSeed(5));
    sendState();
  }

  void sendInfo() => connection!.receive(InfoMessage(info));

  void sendState([List<Command> commands = const []]) => connection!.receive(
    StateMessage(
      info: info,
      view: viewFor(state!, 0),
      report: report,
      notices: notices,
      commands: commands,
    ),
  );

  /// Everybody has finished.
  void play() {
    final result = resolveRound(state!, [
      connection!.sent.last.commands,
      const [],
      const [],
    ]);
    state = result.state;
    report = result.events.first;
    seat(0);
    sendState();
  }
}

class FakeConnection implements GameConnection {
  FakeConnection(this._server, this.ticket) {
    scheduleMicrotask(() {
      if (_messages.isClosed) return;
      online = true;
      if (_server.state != null) _server.sendState();
      _server.sendInfo();
    });
  }

  final FakeServer _server;
  final _messages = StreamController<ServerMessage>.broadcast(sync: true);
  final _changes = StreamController<void>.broadcast(sync: true);

  /// All orders, and whether the server has received the last ones.
  final sent = <OrdersMessage>[];
  @override
  bool isSending = false;
  @override
  bool online = false;
  @override
  ServerError? error;
  int backs = 0, leaves = 0;

  void receive(ServerMessage message) => _messages.add(message);

  void change() => _changes.add(null);

  @override
  Uri get server => testServer;
  @override
  final String ticket;
  @override
  Stream<ServerMessage> get messages => _messages.stream;
  @override
  Stream<void> get changes => _changes.stream;

  @override
  void send(int round, List<Command> commands, {required bool done}) {
    sent.add(OrdersMessage(sent.length, round, commands, done: done));
    isSending = true;
  }

  @override
  bool leave() {
    leaves++;
    return true;
  }

  @override
  void back() => backs++;
  @override
  void retry() {}
  @override
  void check() {}
  @override
  Future<void> close() async {
    await _messages.close();
    await _changes.close();
  }

  @override
  Duration get retryAfter => Duration.zero;
  @override
  Duration get pingEvery => Duration.zero;
  @override
  Duration get answerWithin => Duration.zero;
}
