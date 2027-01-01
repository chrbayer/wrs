import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Locale, Scrollable;
import 'package:flutter_test/flutter_test.dart';
import 'package:turn_frame_app/turn_frame_app.dart';
import 'package:wrs_app/main.dart';
import 'package:wrs_app/online/online_store.dart';
import 'package:wrs_app/screens/game_screen.dart';
import 'package:wrs_app/session/save_store.dart';
import 'package:wrs_protocol/client.dart';

import 'fake_server.dart';
import 'helpers.dart';

void main() {
  const channel = MethodChannel('turn_frame/alerts');

  testWidgets('a notification opens its game, which counts as seen', (
    tester,
  ) async {
    final server = FakeServer();
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call);
      return call.method == 'state'
          ? {
              'decided': true,
              'enabled': true,
              'permitted': true,
              'service': null,
            }
          : null;
    });
    final store = SaveStore(MemoryStorage());
    final online = OnlineStore(
      store,
      alerts: TurnAlerts(version: protocolVersion, scheme: OnlineStore.scheme),
    );
    final ticket = 'ticket-${'x' * 30}';
    await online.add(OnlineTicket(testServer, ticket, names: const ['Anna']));
    await tester.pumpWidget(
      WrsApp(store: store, online: online, locale: const Locale('de')),
    );
    await tester.pumpAndSettle();
    final games = calls.lastWhere((c) => c.method == 'games').arguments as Map;
    final link = ((games['games'] as List).single as Map)['link'] as String;

    // As Flutter passes on the intent of a notification.
    Future<void> tap() async {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'flutter/navigation',
        const JSONMethodCodec().encodeMethodCall(
          MethodCall('pushRouteInformation', {'location': link, 'state': null}),
        ),
        (_) {},
      );
      await tester.pumpAndSettle();
    }

    await tap();
    expect(find.text('ABC234'), findsOneWidget);
    expect(calls.where((c) => c.method == 'seen'), isEmpty);
    server.start();
    await tester.pumpAndSettle();
    expect(find.byType(GameScreen), findsOneWidget);
    expect(calls.lastWhere((c) => c.method == 'seen').arguments, {
      'ticket': ticket,
      'round': 1,
    });
    // Tapped again, there is still only one connection.
    await tap();
    server.sendState();
    await tester.pumpAndSettle();
    expect(find.byType(GameScreen, skipOffstage: false), findsOneWidget);
  });

  testWidgets('can be switched on in the settings before the first game', (
    tester,
  ) async {
    var enabled = false;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      if (call.method == 'enable') enabled = true;
      return call.method == 'games' || call.method == 'link'
          ? null
          : {
              'decided': enabled,
              'enabled': enabled,
              'permitted': true,
              'service': null,
            };
    });
    final store = SaveStore(MemoryStorage());
    final online = OnlineStore(
      store,
      alerts: TurnAlerts(version: protocolVersion, scheme: OnlineStore.scheme),
    );
    await tester.pumpWidget(
      WrsApp(store: store, online: online, locale: const Locale('de')),
    );
    await tester.pumpAndSettle();
    final list = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(
      find.text('Einstellungen'),
      100,
      scrollable: list,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Einstellungen'));
    await tester.pumpAndSettle();
    final name = find.text('Über Online-Spiele benachrichtigen');
    await tester.scrollUntilVisible(
      name,
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(name);
    await tester.pumpAndSettle();
    expect(enabled, isTrue);
    expect(find.textContaining('etwa alle 15 Minuten'), findsOneWidget);
  });
}
