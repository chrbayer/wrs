import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';
import 'package:wrs_ai/wrs_ai.dart';
import 'package:wrs_core/wrs_core.dart';
import 'package:wrs_protocol/client.dart';
import 'package:wrs_server/src/legal.dart';
import 'package:wrs_server/wrs_server.dart';

/// A player with a connection, as the app would have.
class Player {
  Player(Uri server, this.ticket)
    : connection = GameConnection(
        server,
        ticket,
        retryAfter: const Duration(milliseconds: 20),
      ) {
    connection.messages.listen((m) {
      switch (m) {
        case InfoMessage():
          info = m.info;
        case StateMessage():
          info = m.info;
          state = m;
        case _:
      }
      _changed.add(null);
    });
    connection.changes.listen((_) => _changed.add(null));
    addTearDown(connection.close);
  }

  final String ticket;
  final GameConnection connection;
  final _changed = StreamController<void>.broadcast();
  GameInfo? info;
  StateMessage? state;

  PlayerView get view => state!.view;
  int get round => state?.view.round ?? 0;

  Future<void> until(bool Function() condition) async {
    final limit = DateTime.now().add(const Duration(seconds: 10));
    while (!condition()) {
      final left = limit.difference(DateTime.now());
      await _changed.stream.first.timeout(left);
    }
  }

  void order(List<Command> commands, {bool done = false}) =>
      connection.send(round, commands, done: done);

  /// Ends the round like a computer would.
  void finish() => order(computerCommands(view), done: true);
}

void main() {
  late Directory folder;

  setUp(() => folder = Directory.systemTemp.createTempSync('wrs'));
  tearDown(() => folder.deleteSync(recursive: true));

  Future<(WrsServer, ServerApi)> start({
    String password = '',
    int maxGames = 200,
    String? web,
    Operator? operator,
    int port = 0,
    Duration grace = const Duration(hours: 1),
  }) async {
    final server = await WrsServer.start(
      ServerConfig(
        port: port,
        database: '${folder.path}/wrs.db',
        password: password,
        maxGames: maxGames,
        web: web,
        operator: operator,
        graceAfterStart: grace,
      ),
    );
    addTearDown(server.stop);
    final api = ServerApi(Uri.parse('http://127.0.0.1:${server.port}/'));
    addTearDown(api.close);
    return (server, api);
  }

  GameRequest request({
    List<SeatKind> others = const [SeatKind.open],
    int? limit,
    String password = '',
  }) => GameRequest(
    name: 'Anna',
    others: others,
    config: ViewConfig.of(
      GameConfig(seed: 0, players: others.length + 1, size: GalaxySize.small),
    ),
    limitSeconds: limit,
    password: password,
  );

  /// Changes the file while the server is down.
  void edit(String sql) {
    final db = sqlite3.open('${folder.path}/wrs.db');
    db.execute(sql);
    db.close();
  }

  Matcher refuses(ServerError error) =>
      throwsA(isA<ServerException>().having((e) => e.error, 'error', error));

  Future<GameInfo?> info(ServerApi api, String ticket) async =>
      (await api.status([ticket])).single;

  /// A running game of two humans, perhaps with [computers].
  Future<(Player, Player)> pair(
    ServerApi api, {
    int? limit,
    int computers = 0,
  }) async {
    final anna = Player(
      api.server,
      await api.create(
        request(
          limit: limit,
          others: [
            SeatKind.open,
            for (var i = 0; i < computers; i++) SeatKind.computer,
          ],
        ),
      ),
    );
    await anna.until(() => anna.info != null);
    final ben = Player(api.server, await api.join(anna.info!.code!, 'Ben'));
    await anna.until(() => anna.state != null);
    await ben.until(() => ben.state != null);
    return (anna, ben);
  }

  group('before the start', () {
    test('everyone gets a seat, the last one starts the game', () async {
      final (_, api) = await start();
      final ticket = await api.create(
        request(others: [SeatKind.open, SeatKind.rush, SeatKind.open]),
      );
      final lobby = (await info(api, ticket))!;
      expect(lobby.status, GameStatus.lobby);
      expect(lobby.code, matches(RegExp(r'^[A-Z2-9]{6}$')));

      final ben = await api.join(lobby.code!.toLowerCase(), ' Ben ');
      expect(
        [for (final s in (await info(api, ben))!.seats) s.name],
        ['Anna', 'Ben', '', ''],
      );
      final cleo = await api.join(lobby.code!, 'Cleo');
      final running = (await info(api, cleo))!;
      expect(running.status, GameStatus.running);
      expect(running.code, isNull);
      expect((running.seat, running.round), (3, 1));
      expect({ticket, ben, cleo}, hasLength(3));
      // How a computer plays is nobody's business.
      expect(running.seats[2].kind, SeatKind.computer);
      await expectLater(
        api.join(lobby.code!, 'Dora'),
        refuses(ServerError.unknownCode),
      );
    });

    test('only the creator may start early, computers fill up', () async {
      final (_, api) = await start();
      final ticket = await api.create(
        request(others: [SeatKind.open, SeatKind.open]),
      );
      final ben = await api.join((await info(api, ticket))!.code!, 'Ben');
      await expectLater(api.start(ben), refuses(ServerError.notAllowed));
      await api.start(ticket);
      final running = (await info(api, ben))!;
      expect(running.status, GameStatus.running);
      expect(running.seats[2].kind, SeatKind.computer);
      await expectLater(api.start(ticket), refuses(ServerError.tooLate));
      await expectLater(api.leave(ben), refuses(ServerError.tooLate));
    });

    test('players may leave, and the creator ends it for all', () async {
      final (_, api) = await start();
      final ticket = await api.create(
        request(others: [SeatKind.open, SeatKind.open]),
      );
      final ben = await api.join((await info(api, ticket))!.code!, 'Ben');
      await api.leave(ben);
      expect(await info(api, ben), isNull);
      expect((await info(api, ticket))!.seats[1].kind, SeatKind.open);
      await api.leave(ticket);
      expect(await info(api, ticket), isNull);
    });

    test('open games are listed without names and codes', () async {
      final (_, api) = await start();
      final ticket = await api.create(
        request(others: [SeatKind.open, SeatKind.forAll, SeatKind.rush]),
      );
      await api.create(request());
      final listed = (await api.openGames()).single;
      expect(listed.seats, [
        SeatKind.human,
        SeatKind.open,
        SeatKind.forAll,
        SeatKind.computer,
      ]);
      final text = jsonEncode(listed.toJson());
      expect(text, isNot(contains('Anna')));
      final code = (await info(api, ticket))!.code!;
      expect(text, isNot(contains(code)));

      final cleo = await api.joinOpen(listed.id, 'Cleo');
      expect((await info(api, cleo))!.seat, 2);
      expect(await api.openGames(), isEmpty);
      // The other seat is for somebody who was invited.
      await expectLater(
        api.joinOpen(listed.id, 'Dora'),
        refuses(ServerError.tooLate),
      );
      expect((await info(api, await api.join(code, 'Ben')))!.seat, 1);
    });

    test('a waiting game survives a restart', () async {
      final (server, api) = await start();
      final ticket = await api.create(request());
      final code = (await info(api, ticket))!.code!;
      await server.stop();
      final (_, again) = await start();
      await again.join(code, 'Ben');
      expect((await info(again, ticket))!.status, GameStatus.running);
    });
  });

  group('a round', () {
    test('is played once all have finished', () async {
      final (_, api) = await start();
      final (anna, ben) = await pair(api, computers: 1);
      expect(anna.view.player, 0);
      expect(ben.view.player, 1);
      for (var round = 1; round <= 12; round++) {
        expect((anna.round, ben.round), (round, round));
        anna.finish();
        await ben.until(() => ben.info!.seats[0].ready);
        expect(ben.round, round);
        ben.finish();
        await anna.until(() => anna.round > round);
        await ben.until(() => ben.round > round);
      }
      expect((anna.round, ben.round), (13, 13));
    });

    test('shows nobody what the others plan', () async {
      final (_, api) = await start();
      final (anna, ben) = await pair(api);
      final home = anna.view.ownStars.single;
      anna.order([SetProduction(home.id, Production.upgrade)], done: true);
      await ben.until(() => ben.info!.seats[0].ready);
      expect(ben.state!.commands, isEmpty);
      expect(ben.view.stars[home.id]?.production, isNull);
      expect(ben.view.stars.length, lessThan(GalaxySize.small.stars(2)));
    });

    test('can be changed until the others have finished', () async {
      final (_, api) = await start();
      final (anna, ben) = await pair(api);
      final home = anna.view.ownStars.single.id;
      anna.order([SetProduction(home, Production.upgrade)], done: true);
      await ben.until(() => ben.info!.seats[0].ready);
      anna.order([SetProduction(home, Production.battery)]);
      await ben.until(() => !ben.info!.seats[0].ready);
      ben.finish();
      await anna.until(() => anna.info!.seats[1].ready);
      expect(anna.round, 1);
      anna.order([SetProduction(home, Production.battery)], done: true);
      await anna.until(() => anna.round == 2);
      expect(anna.view.stars[home]!.production, Production.battery);
    });

    test('goes on with another device where it was', () async {
      final (_, api) = await start();
      final (anna, _) = await pair(api);
      final home = anna.view.ownStars.single.id;
      anna.order([SetProduction(home, Production.upgrade)]);
      await anna.until(() => !anna.connection.isSending);
      final tablet = Player(api.server, anna.ticket);
      await tablet.until(() => tablet.state != null);
      expect(
        (tablet.state!.commands.single as SetProduction).production,
        Production.upgrade,
      );
      await anna.until(() => anna.connection.error != null);
      expect(anna.connection.error, ServerError.replaced);
    });

    test('is not touched by orders for an older one', () async {
      final (_, api) = await start();
      final (anna, ben) = await pair(api);
      final home = anna.view.ownStars.single.id;
      anna.finish();
      ben.finish();
      await anna.until(() => anna.round == 2);
      anna.connection.send(1, [
        SetProduction(home, Production.battery),
      ], done: true);
      await anna.until(() => !anna.connection.isSending);
      expect((await info(api, anna.ticket))!.me.ready, isFalse);
    });

    test('takes no harm from impossible orders', () async {
      final (_, api) = await start();
      final (anna, ben) = await pair(api, computers: 1);
      final home = anna.view.ownStars.single;
      final foreign = ben.view.ownStars.single.id;
      final other = anna.view.stars.values
          .firstWhere((s) => s.owner == null)
          .id;
      anna.order([
        SendFleet(home.id, other, const Force(fighters: 100000)),
        SendFleet(home.id, other, const Force(fighters: -5, bombers: 5)),
        SendFleet(home.id, -1, const Force(fighters: 1)),
        SendFleet(foreign, home.id, const Force(fighters: 1)),
        SetProduction(foreign, Production.battery),
        SetProduction(9999, Production.battery),
        SetTransfer(home.id, Transfer(home.id)),
        SetTransfer(home.id, const Transfer(-7, keep: -100000)),
        const OfferPact(77, vision: true),
        const OfferPact(-1, vision: true),
        const RevokeOffer(50),
        const EndPact(),
      ], done: true);
      ben.order(const [], done: true);
      await anna.until(() => anna.round == 2);
      expect(anna.view.fleets, isEmpty);
      expect(anna.view.ownShips, home.force!.total + home.rate);
      await ben.until(() => ben.round == 2);
      expect(ben.view.ownStars.single.production, Production.fighters);
    });

    test('is reported until it has been read', () async {
      final (_, api) = await start();
      final (anna, ben) = await pair(api, limit: 3600);
      final home = anna.view.ownStars.single.id;
      // An upgrade is reported after some rounds.
      while (anna.state!.report.isEmpty) {
        final round = anna.round;
        anna.order([SetProduction(home, Production.upgrade)], done: true);
        ben.order(const [], done: true);
        await anna.until(() => anna.round > round);
        await ben.until(() => ben.round > round);
      }
      expect(anna.state!.report.single, isA<Upgraded>());
      // Coming back shows it again.
      final again = Player(api.server, anna.ticket);
      await again.until(() => again.state != null);
      expect(again.state!.report.single, isA<Upgraded>());
      final round = again.round;
      again.order(const [], done: true);
      ben.order(const [], done: true);
      await again.until(() => again.round > round);
      expect(again.state!.report.whereType<Upgraded>(), hasLength(lessThan(2)));
    });

    test('is lost by nobody if the server restarts', () async {
      final (server, api) = await start();
      final (anna, ben) = await pair(api);
      final home = anna.view.ownStars.single.id;
      anna.order([SetProduction(home, Production.upgrade)], done: true);
      await anna.until(() => !anna.connection.isSending);
      final port = server.port;
      await server.stop();
      await ben.until(() => !ben.connection.online);
      // Given while there is no connection.
      ben.finish();
      await start(port: port);
      await ben.until(() => ben.round == 2);
      await anna.until(() => anna.round == 2);
      expect(anna.view.stars[home]!.production, Production.upgrade);
    });
  });

  test('a whole game comes to its end', () async {
    final (_, api) = await start();
    final (anna, ben) = await pair(api);
    while (anna.view.winner == null && anna.round < 300) {
      final round = anna.round;
      anna.finish();
      // Does nothing at all, so that it does not take long.
      ben.order(const [], done: true);
      await anna.until(() => anna.round > round);
      await ben.until(() => ben.round > round);
    }
    expect(anna.view.winner, 0);
    expect(ben.info!.status, GameStatus.finished);
    expect(ben.info!.isOut, isTrue);
    expect(ben.info!.needsMe, isFalse);
    // Now there is nothing to hide any more.
    expect(ben.view.stars.length, greaterThan(anna.view.ownStars.length - 1));
  }, timeout: const Timeout(Duration(minutes: 1)));

  group('time', () {
    test('runs out, and the computer takes over until the return', () async {
      final (server, api) = await start(grace: Duration.zero);
      var (anna, ben) = await pair(api, limit: 3600);
      expect(anna.info!.remainingSeconds, inInclusiveRange(3590, 3600));
      final home = ben.view.ownStars.single.id;
      ben.order([SetProduction(home, Production.battery)]);
      await ben.until(() => !ben.connection.isSending);
      var current = server;
      for (var missed = 1; missed <= 3; missed++) {
        anna.finish();
        await anna.until(() => anna.info!.me.ready);
        await anna.connection.close();
        await ben.connection.close();
        await current.stop();
        edit('UPDATE games SET deadline = 0');
        final (next, api) = await start(grace: Duration.zero);
        current = next;
        anna = Player(api.server, anna.ticket);
        await anna.until(() => anna.round == missed + 1);
        expect(anna.info!.seats[1].missed, missed);
        expect(
          anna.state!.notices.map((n) => (n.kind, n.seat)),
          contains((NoticeKind.missedRound, 1)),
        );
        ben = Player(api.server, ben.ticket);
        await ben.until(() => ben.state != null);
        // What had been planned was carried out.
        if (missed == 1) {
          expect(ben.view.stars[home]!.production, Production.battery);
        }
      }
      expect(anna.info!.seats[1].away, isTrue);
      // Nobody has to wait for Ben any more.
      anna.finish();
      await anna.until(() => anna.round == 5);
      ben.connection.back();
      await anna.until(() => !anna.info!.seats[1].away);
      anna.finish();
      await anna.until(() => anna.info!.me.ready);
      expect(anna.round, 5);
    });

    test('is granted after the server was down', () async {
      final (server, api) = await start();
      final (anna, _) = await pair(api, limit: 86400);
      await server.stop();
      edit('UPDATE games SET deadline = 0');
      final (_, again) = await start();
      final now = (await info(again, anna.ticket))!;
      expect(now.round, 1);
      expect(now.remainingSeconds, inInclusiveRange(3500, 3600));
    });
  });

  test('a player can leave the game to the computer', () async {
    final (_, api) = await start();
    final (anna, ben) = await pair(api, limit: 3600);
    ben.connection.leave();
    await anna.until(() => anna.info!.seats[1].away);
    anna.finish();
    await anna.until(() => anna.round == 2);
    // Without anybody, the game rests.
    anna.connection.leave();
    await anna.until(() => anna.info!.me.away);
    final now = (await info(api, anna.ticket))!;
    expect((now.round, now.remainingSeconds), (2, null));
    // Giving orders is a sign of life as well.
    ben.order(const [], done: true);
    await ben.until(() => ben.round == 3);
    expect(ben.info!.me.away, isFalse);
  });

  test('a lost ticket is replaced for all to see', () async {
    final (_, api) = await start();
    final (anna, ben) = await pair(api);
    await expectLater(
      api.replaceTicket(ben.ticket, 0),
      refuses(ServerError.notAllowed),
    );
    final fresh = await api.replaceTicket(anna.ticket, 1);
    await ben.until(() => ben.connection.error != null);
    expect(ben.connection.error, ServerError.unknownTicket);
    final again = Player(api.server, fresh);
    await again.until(() => again.state != null);
    expect(again.view.player, 1);
    await anna.until(() => anna.state!.notices.isNotEmpty);
    expect(anna.state!.notices.single.kind, NoticeKind.newTicket);
  });

  test('neither tickets nor passwords are in the file', () async {
    final (server, api) = await start(password: 'geheim');
    final ticket = await api.create(request(password: 'geheim'));
    await server.stop();
    for (final file in folder.listSync().whereType<File>()) {
      final text = latin1.decode(file.readAsBytesSync());
      expect(text, isNot(contains(ticket)));
      expect(text, isNot(contains('geheim')));
    }
  });

  group('protection', () {
    test('a password for creating, but not for joining', () async {
      final (_, api) = await start(password: 'geheim');
      expect(await api.needsPassword(), isTrue);
      await expectLater(
        api.create(request()),
        refuses(ServerError.wrongPassword),
      );
      final ticket = await api.create(request(password: 'geheim'));
      await api.join((await info(api, ticket))!.code!, 'Ben');
    });

    test('guessing codes is stopped', () async {
      final (_, api) = await start();
      for (var i = 0; i < 10; i++) {
        await expectLater(
          api.join('AAAAA${'BCDEFGHJKL'[i]}', 'Eve'),
          refuses(ServerError.unknownCode),
        );
      }
      await expectLater(
        api.join('AAAAAA', 'Eve'),
        refuses(ServerError.tooManyAttempts),
      );
    });

    test('nobody can fill the server alone', () async {
      final (_, api) = await start();
      for (var i = 0; i < 20; i++) {
        await api.create(request());
      }
      await expectLater(
        api.create(request()),
        refuses(ServerError.tooManyAttempts),
      );
    });

    test('the number of games is limited', () async {
      final (_, api) = await start(maxGames: 1);
      await api.create(request());
      await expectLater(api.create(request()), refuses(ServerError.serverFull));
    });

    test('nonsense on the connection ends it', () async {
      final (server, api) = await start();
      final (anna, _) = await pair(api);
      for (final text in [
        'nonsense',
        '{"t":"hello","ticket":"${'x' * 32}","version":$protocolVersion}',
        '{"t":"hello","ticket":"${anna.ticket}","version":0}',
        '{"t":"orders","nr":1,"round":1,"commands":[],"done":true}',
      ]) {
        final socket = await WebSocket.connect(
          'ws://127.0.0.1:${server.port}/api/play',
        );
        socket.add(text);
        final answer =
            jsonDecode(await socket.first as String) as Map<String, dynamic>;
        expect(answer['t'], 'error', reason: text);
      }
      // Anna is still there.
      anna.finish();
      await anna.until(() => anna.info!.me.ready);
    });
  });

  group('pages', () {
    Future<(int, String)> get(ServerApi api, String path) async {
      final client = HttpClient();
      try {
        final socket = await Socket.connect('127.0.0.1', api.server.port);
        socket.write(
          'GET $path HTTP/1.1\r\nHost: x\r\nConnection: close\r\n\r\n',
        );
        final text = await utf8.decodeStream(socket);
        return (int.parse(text.split(' ')[1]), text);
      } finally {
        client.close();
      }
    }

    test('name the operator, if there is one', () async {
      final (server, api) = await start(
        operator: const Operator(['Kim <Lee>', 'Weg 1'], 'kim@example.org'),
      );
      final pages = await api.legal('de');
      expect(
        [for (final p in pages) p.title],
        ['Impressum', 'Datenschutzerklärung'],
      );
      final (status, text) = await get(api, '/impressum');
      expect(status, 200);
      expect(text, contains('Kim &lt;Lee&gt;'));
      await server.stop();
      final (_, without) = await start();
      expect(await without.legal('de'), isEmpty);
      expect((await get(without, '/impressum')).$1, 404);
    });

    test('are not kept by browsers without asking', () async {
      File('${folder.path}/web/index.html')
        ..createSync(recursive: true)
        ..writeAsStringSync('old');
      final (_, api) = await start(web: '${folder.path}/web');
      final client = HttpClient();
      addTearDown(() => client.close(force: true));
      final first = await (await client.getUrl(api.server)).close();
      await first.drain<void>();
      expect(first.headers.value('cache-control'), 'no-cache');
      // Nothing is sent again as long as it is the same.
      final again = await client.getUrl(api.server);
      again.headers.set(
        'if-modified-since',
        first.headers.value('last-modified')!,
      );
      final second = await again.close();
      await second.drain<void>();
      expect(second.statusCode, HttpStatus.notModified);
      expect(second.headers.value('cache-control'), 'no-cache');
    });

    test('are only those of the web app', () async {
      final web = Directory('${folder.path}/web')..createSync();
      File('${web.path}/index.html').writeAsStringSync('hello');
      final (_, api) = await start(web: web.path);
      expect((await get(api, '/')).$2, contains('hello'));
      for (final path in ['/../wrs.db', '/%2e%2e/wrs.db', '/..%2fwrs.db']) {
        expect((await get(api, path)).$1, isNot(200), reason: path);
      }
    });
  });

  test('the environment is read with care', () {
    final config = ServerConfig.fromEnvironment({
      'WRS_PORT': '1234',
      'WRS_OPERATOR': 'Kim Lee; Weg 1',
      'WRS_EMAIL': 'kim@example.org',
    });
    expect((config.port, config.operator!.lines.length), (1234, 2));
    for (final wrong in [
      {'WRS_PORT': 'x'},
      {'WRS_BEHIND_PROXY': 'maybe'},
      {'WRS_TLS_CERT': 'a'},
      {'WRS_OPERATOR': 'Kim'},
    ]) {
      expect(() => ServerConfig.fromEnvironment(wrong), throwsFormatException);
    }
  });
}
