import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';
import 'package:wrs_core/wrs_core.dart';
import 'package:wrs_protocol/client.dart';
import 'package:wrs_server/wrs_server.dart';

/// Who is woken, and when. How that is done is tested with the shared frame.
void main() {
  late Directory folder;
  setUp(() => folder = Directory.systemTemp.createTempSync('wrs'));
  tearDown(() => folder.deleteSync(recursive: true));

  Future<(WrsServer, ServerApi)> start({
    bool localPush = true,
    Duration grace = const Duration(hours: 1),
  }) async {
    final server = await WrsServer.start(
      ServerConfig(
        port: 0,
        database: '${folder.path}/wrs.db',
        localPush: localPush,
        graceAfterStart: grace,
      ),
    );
    addTearDown(server.stop);
    final api = ServerApi(Uri.parse('http://127.0.0.1:${server.port}/'));
    addTearDown(api.close);
    return (server, api);
  }

  /// A push service, and whom it was asked to wake.
  Future<(String, List<String>)> service() async {
    final http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => http.close(force: true));
    final got = <String>[];
    http.listen((r) async {
      await r.drain<void>();
      got.add(r.uri.path.substring(1));
      r.response.statusCode = 201;
      await r.response.close();
    });
    return ('http://127.0.0.1:${http.port}', got);
  }

  Future<void> notify(ServerApi api, String ticket, String? address) =>
      api.post('notify', {
        'tickets': [ticket, 'unknown'],
        'address': address,
      });

  Future<Map<String, dynamic>> news(ServerApi api, String ticket) async =>
      ((await api.post('news', {
                    'tickets': [ticket],
                  }))['games']
                  as List)
              .single
          as Map<String, dynamic>;

  /// Anna waits for two others, perhaps with a [limit] for each round.
  Future<String> create(ServerApi api, {int? limit}) => api.create(
    GameRequest(
      name: 'Anna',
      others: const [SeatKind.open, SeatKind.open],
      config: ViewConfig.of(
        const GameConfig(seed: 0, players: 3, size: GalaxySize.small),
      ),
      limitSeconds: limit,
      password: '',
    ),
  );

  Future<String> join(ServerApi api, String anna, String name) async =>
      api.join((await api.status([anna])).single!.code!, name);

  Future<void> finish(ServerApi api, String ticket, int round) async {
    final c = GameConnection(api.server, ticket);
    await c.messages.firstWhere((m) => m is StateMessage);
    c.send(round, const [], done: true);
    await c.messages.firstWhere(
      (m) =>
          m is InfoMessage && m.info.me.ready ||
          m is StateMessage && m.view.round > round,
    );
    // Not while the message is still being delivered.
    await Future<void>.delayed(Duration.zero);
    await c.close();
  }

  Future<void> until(bool Function() done) async {
    for (var i = 0; !done() && i < 500; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(done(), isTrue);
  }

  /// Long enough for a message that should not come.
  Future<void> pause() =>
      Future<void>.delayed(const Duration(milliseconds: 250));

  test('joining, the start and each new round wake the right ones', () async {
    final (_, api) = await start();
    final (address, got) = await service();
    final anna = await create(api);
    await notify(api, anna, '$address/anna');
    expect(await news(api, anna), {
      'phase': 'lobby',
      'round': 0,
      'needsMe': false,
      'creator': true,
      'people': ['Anna'],
      'free': 2,
    });
    final ben = await join(api, anna, 'Ben');
    await until(() => got.isNotEmpty);
    expect(got, ['anna']);
    expect((await news(api, anna))['people'], ['Anna', 'Ben']);
    await notify(api, ben, '$address/ben');
    got.clear();

    final cleo = await join(api, anna, 'Cleo');
    await notify(api, cleo, '$address/cleo');
    await until(() => got.length > 1);
    expect(got..sort(), ['anna', 'ben']);
    got.clear();

    await finish(api, anna, 1);
    await finish(api, ben, 1);
    await pause();
    // They only wait for Cleo.
    expect(got, isEmpty);
    expect((await news(api, ben))['needsMe'], isFalse);
    expect((await news(api, cleo))['needsMe'], isTrue);
    await notify(api, ben, null);
    await finish(api, cleo, 1);
    await until(() => got.length > 1);
    await pause();
    expect(got..sort(), ['anna', 'cleo']);
    expect(await news(api, anna), {
      'phase': 'running',
      'round': 2,
      'needsMe': true,
      'creator': true,
      'people': ['Anna', 'Ben', 'Cleo'],
      'free': 0,
    });
  });

  test('whoever missed a round is woken for the next one', () async {
    final (server, api) = await start();
    final (address, got) = await service();
    final anna = await create(api, limit: 3600);
    await join(api, anna, 'Ben');
    await join(api, anna, 'Cleo');
    await notify(api, anna, '$address/anna');
    await server.stop();
    sqlite3.open('${folder.path}/wrs.db')
      ..execute('UPDATE games SET deadline = 0')
      ..close();
    final (_, again) = await start(grace: Duration.zero);
    await until(() => got.isNotEmpty);
    expect((await news(again, anna))['round'], 2);
    await pause();
    expect(got, ['anna']);
  });

  test('nobody is forgotten because of a restart', () async {
    var (server, api) = await start();
    final anna = await create(api);
    await notify(api, anna, 'http://127.0.0.1:1/');
    await join(api, anna, 'Ben');
    await pause();
    await server.stop();
    final (address, got) = await service();
    sqlite3.open('${folder.path}/wrs.db')
      ..execute('UPDATE tickets SET push = ? WHERE push IS NOT NULL', [
        '$address/anna',
      ])
      ..close();
    (server, api) = await start();
    await until(() => got.isNotEmpty);
    await pause();
    await server.stop();
    await start();
    await pause();
    expect(got, ['anna']);
  });

  test('addresses in the own network need permission', () async {
    final (_, api) = await start(localPush: false);
    final anna = await create(api);
    await expectLater(
      notify(api, anna, 'http://192.168.1.2/x'),
      throwsA(isA<ServerException>()),
    );
    await notify(api, anna, 'https://ntfy.sh/x');
  });

  test('a file of the first version is brought up to date', () async {
    final (server, api) = await start();
    final anna = await create(api);
    await server.stop();
    sqlite3.open('${folder.path}/wrs.db')
      ..execute('ALTER TABLE tickets DROP COLUMN push')
      ..execute('ALTER TABLE tickets DROP COLUMN wake')
      ..execute('PRAGMA user_version = 1')
      ..execute(
        "UPDATE games SET request = json_remove(request, '\$.config.rules')",
      )
      ..close();
    final (_, again) = await start();
    await notify(again, anna, 'http://127.0.0.1:1/');
    expect((await news(again, anna))['phase'], 'lobby');
  });
}
