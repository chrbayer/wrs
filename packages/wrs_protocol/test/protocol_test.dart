import 'dart:convert';

import 'package:wrs_ai/wrs_ai.dart';
import 'package:wrs_core/wrs_core.dart';
import 'package:wrs_protocol/wrs_protocol.dart';
import 'package:test/test.dart';

void main() {
  group('links', () {
    final server = Uri.parse('https://play.example.org/');
    final ticket = 'a-_Z' * 8;

    test('survive sharing', () {
      for (final link in [
        GameLink.join(server, 'ABC234'),
        GameLink.ticket(server, ticket),
      ]) {
        for (final text in ['$link', ' $link\n']) {
          final parsed = GameLink.parse(text)!;
          expect(parsed.server, server, reason: text);
          expect(parsed.code, link.code);
          expect(parsed.ticket, link.ticket);
        }
      }
    });

    test('work below a path and with a port', () {
      final server = Uri.parse('http://192.168.1.5:8080/wrs/');
      final link = GameLink.parse('${GameLink.join(server, 'ABC234')}')!;
      expect(link.server, server);
    });

    test('are understood as the route of the web app', () {
      final link = GameLink.parse('/join/ABC234', here: server)!;
      expect((link.server, link.code), (server, 'ABC234'));
      expect(GameLink.parse('/', here: server), isNull);
    });

    test('may be plain codes', () {
      expect(GameLink.parse('abc 234')!.code, 'ABC234');
      expect(GameLink.parse('ABC-234')!.code, 'ABC234');
    });

    test('that make no sense are refused', () {
      for (final text in [
        '',
        'ABC23',
        'ABC10O',
        'https://example.org/',
        'https://example.org/#/join/ABC',
        'https://example.org/#/ticket/x',
        'https://example.org/#/other/ABC234',
        '::',
      ]) {
        expect(GameLink.parse(text), isNull, reason: text);
      }
    });
  });

  test('server addresses are completed', () {
    for (final (text, address) in [
      ('play.example.org', 'https://play.example.org/'),
      ('http://play.example.org', 'http://play.example.org/'),
      ('192.168.1.5:8080', 'http://192.168.1.5:8080/'),
      ('localhost:8080', 'http://localhost:8080/'),
      ('desk.local', 'http://desk.local/'),
      ('example.org/wrs?x=1#y', 'https://example.org/wrs/'),
    ]) {
      expect('${serverAddress(text)}', address);
    }
    expect(serverAddress(''), isNull);
    expect(serverAddress('ftp://example.org'), isNull);
  });

  test('names fit into one line', () {
    expect(cleanName('  Kim\n\u202eLee '), 'Kim Lee');
    expect(cleanName('x' * 50), hasLength(20));
    expect(cleanName('🚀' * 30).runes, hasLength(20));
    expect(() => cleanName(' \n'), throwsFormatException);
  });

  test('a state looks the same on the other side', () {
    var state = newGame(const GameConfig(seed: 3, players: 3));
    var events = const <List<GameEvent>>[];
    for (var i = 0; i < 40; i++) {
      final result = resolveRound(state, [
        for (var p = 0; p < 3; p++) computerCommands(viewFor(state, p)),
      ]);
      state = result.state;
      events = result.events;
    }
    for (var p = 0; p < 3; p++) {
      final view = viewFor(state, p);
      final message = StateMessage(
        info: GameInfo(
          status: GameStatus.running,
          seat: p,
          seats: const [SeatInfo(name: 'Kim', kind: SeatKind.human)],
          code: null,
          config: view.config,
          limitSeconds: 60,
          round: state.round,
          remainingSeconds: 12,
        ),
        view: view,
        report: events[p],
        notices: const [Notice(NoticeKind.away, 1)],
        commands: computerCommands(view),
      );
      final text = jsonEncode(message.toJson());
      final copy = ServerMessage.fromJson(
        jsonDecode(text) as Map<String, dynamic>,
      );
      expect(jsonEncode(copy.toJson()), text);
      expect(text, isNot(contains('seed')));
    }
  });

  test('orders look the same on the other side', () {
    const orders = [
      SendFleet(1, 2, Force(fighters: 3, bombers: 1)),
      SetProduction(1, Production.battery),
      SetTransfer(1, Transfer(2, keep: 4)),
      SetTransfer(1, null),
      OfferPact(2, vision: true),
      RevokeOffer(2),
      EndPact(),
    ];
    final text = jsonEncode(
      const OrdersMessage(7, 3, orders, done: true).toJson(),
    );
    final copy = ClientMessage.fromJson(
      jsonDecode(text) as Map<String, dynamic>,
    );
    expect(jsonEncode(copy.toJson()), text);
  });

  test('a game needs as many seats as players', () {
    GameRequest read(int players, List<SeatKind> others, [int? limit]) =>
        GameRequest.fromJson(
          jsonDecode(
            jsonEncode(
              GameRequest(
                name: 'Kim',
                others: others,
                config: ViewConfig.of(GameConfig(seed: 0, players: players)),
                limitSeconds: limit,
              ).toJson(),
            ),
          ) as Map<String, dynamic>,
        );
    expect(read(2, [SeatKind.open]).others, [SeatKind.open]);
    for (final wrong in [
      () => read(3, [SeatKind.open]),
      () => read(1, []),
      () => read(5, List.filled(4, SeatKind.open)),
      () => read(2, [SeatKind.human]),
      () => read(2, [SeatKind.open], 5),
    ]) {
      expect(wrong, throwsFormatException);
    }
  });
}
