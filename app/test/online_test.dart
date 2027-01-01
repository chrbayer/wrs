import 'package:turn_frame_app/turn_frame_app.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wrs_app/main.dart';
import 'package:wrs_app/online/create_screen.dart';
import 'package:wrs_app/online/link_screen.dart';
import 'package:wrs_app/online/online_session.dart';
import 'package:wrs_app/online/online_store.dart';
import 'package:wrs_app/screens/game_screen.dart';
import 'package:wrs_app/screens/report_sheet.dart';
import 'package:wrs_app/session/save_store.dart';
import 'package:wrs_core/wrs_core.dart';
import 'package:wrs_protocol/client.dart';

import 'fake_server.dart';
import 'helpers.dart';

void main() {
  late FakeServer server;
  late SaveStore store;

  void begin() {
    server = FakeServer();
    store = SaveStore(MemoryStorage());
  }

  /// Opens the only online game from the start screen.
  Future<OnlineSession> open(WidgetTester tester, {String? language}) async {
    await OnlineStore(store)
        .add(OnlineTicket(testServer, 'ticket', names: const ['Anna', 'Ben']));
    await openApp(tester, store, language: language ?? 'de');
    await tester.scrollUntilVisible(find.text('Anna, Ben'), 100);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Anna, Ben'));
    await tester.pumpAndSettle();
    return tester.widget<GameScreen>(find.byType(GameScreen)).session
        as OnlineSession;
  }

  Future<void> submit(WidgetTester tester, String text) async {
    // Or the page scrolls back to the field.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(FilledButton, text));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, text));
    await tester.pumpAndSettle();
  }

  testWidgets('a game is created, joined and begins', (tester) async {
    begin();
    await openApp(tester, store);
    await tester.tap(find.text('Online spielen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Online-Spiel erstellen'));
    await tester.pumpAndSettle();
    expect(find.text('Öffentlicher Server'), findsOneWidget);
    expect(find.text('wrs.criby.de'), findsOneWidget);
    await tester.tap(find.text('Ändern'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Server'), '');
    await submit(tester, 'Spiel erstellen');
    expect(find.textContaining('Adresse eines Servers'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Server'),
      'play.example.org',
    );
    await submit(tester, 'Spiel erstellen');
    expect(find.text('Bitte einen Namen eingeben.'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Dein Name'), 'Anna');
    await tester.ensureVisible(find.text('3'));
    await tester.tap(find.text('3'));
    await tester.pumpAndSettle();
    server.seats = const [
      SeatInfo(name: 'Anna', kind: SeatKind.human),
      SeatInfo(name: '', kind: SeatKind.open),
      SeatInfo(name: '', kind: SeatKind.computer),
    ];
    await submit(tester, 'Spiel erstellen');
    final (_, body) = server.requests.lastWhere((r) => r.$1 == 'create');
    final wish = GameRequest.fromJson(body);
    expect((wish.name, wish.config.players), ('Anna', 3));
    expect(wish.others, [SeatKind.open, SeatKind.open]);

    expect(find.text('ABC234'), findsOneWidget);
    expect(find.byType(QrView), findsOneWidget);
    await tester.ensureVisible(find.text('Computer 1'));
    expect(find.text('Frei'), findsOneWidget);
    server.seats = FakeServer.friends;
    server.connection!.receive(InfoMessage(server.info));
    await tester.pumpAndSettle();
    expect(find.text('Ben'), findsOneWidget);
    server.start();
    await tester.pumpAndSettle();
    expect(find.byType(GameScreen), findsOneWidget);
    // Everything typed in is there again the next time.
    expect(await OnlineStore(store).lastName(), 'Anna');
    expect((await OnlineStore(store).tickets()).single.names, ['Anna', 'Ben']);
    await tester.pumpWidget(WrsApp(key: UniqueKey(), store: store));
    await tester.pumpAndSettle();
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(
          MaterialPageRoute<void>(
            builder: (_) => CreateScreen(store: OnlineStore(store)),
          ),
        )
        .ignore();
    await tester.pumpAndSettle();
    final three = find.widgetWithText(ChoiceChip, '3');
    await tester.ensureVisible(three);
    expect(tester.widget<ChoiceChip>(three).selected, isTrue);
  });

  testWidgets('a round is finished, opened again and played', (tester) async {
    begin();
    server
      ..state = newGame(FakeServer.config.withSeed(5))
      ..remaining = 7300;
    final session = await open(tester);
    expect(find.text('Du bist dran'), findsOneWidget);
    expect(find.text('noch 2 Stunden'), findsOneWidget);
    final home = session.view.ownStars.single.id;
    await tapStar(tester, home);
    await tester.tap(find.text('Ausbau'));
    await tester.pumpAndSettle();
    final sent = server.connection!.sent;
    expect((sent.last.round, sent.last.done), (1, false));
    expect(
      (sent.last.commands.single as SetProduction).production,
      Production.upgrade,
    );
    await tester.tap(find.text('Runde beenden'));
    await tester.pumpAndSettle();
    expect(sent.last.done, isTrue);
    expect(sent.last.commands, hasLength(1));
    expect(find.text('Warten auf Ben'), findsOneWidget);
    // Nothing can be changed now, not even by accident.
    expect(find.text('Ausbau'), findsNothing);
    expect(session.give(SetProduction(home, Production.battery)), isNotNull);

    await tester.tap(find.text('Doch noch ändern'));
    await tester.pumpAndSettle();
    expect(sent.last.done, isFalse);
    await tester.tap(find.text('Batterie'));
    await tester.pumpAndSettle();
    server.seat(1, ready: true);
    server.sendInfo();
    await tester.pumpAndSettle();
    expect(find.text('Fertig: Ben'), findsOneWidget);
    await tester.tap(find.text('Runde beenden'));
    await tester.pumpAndSettle();
    while (server.report.isEmpty) {
      server.play();
      await tester.pumpAndSettle();
      if (server.report.isEmpty) session.endRound();
    }
    // The first battery is reported, and the round can be planned.
    expect(find.byType(ReportSheet), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(session.isReady, isFalse);
    expect(find.text('Runde beenden'), findsOneWidget);
  });

  testWidgets('news waits until the player has closed a sheet', (tester) async {
    begin();
    server.state = newGame(FakeServer.config.withSeed(5));
    await open(tester);
    await tester.tap(find.text('Runde beenden'));
    await tester.pumpAndSettle();
    server.seat(0, ready: true);
    server.sendInfo();
    await tester.tap(find.text('Warten auf Ben'));
    await tester.pumpAndSettle();
    expect(find.textContaining('plant noch · verbunden'), findsOneWidget);
    server.notices = const [Notice(NoticeKind.missedRound, 1)];
    server.seat(1, missed: 1);
    server.play();
    await tester.pumpAndSettle();
    expect(find.byType(ReportSheet), findsNothing);
    expect(find.textContaining('1 Frist versäumt'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.text('Ben war nicht rechtzeitig fertig.'), findsOneWidget);
  });

  testWidgets('a player takes a break and returns', (tester) async {
    begin();
    server.state = newGame(FakeServer.config.withSeed(5));
    await open(tester);
    await tester.tap(find.text('Du bist dran'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dem Computer überlassen'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(FilledButton, 'Dem Computer überlassen'),
    );
    await tester.pumpAndSettle();
    expect(server.connection!.leaves, 1);
    server.seat(0, away: true, ready: true);
    server.sendInfo();
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.text('Der Computer spielt für dich'), findsOneWidget);
    expect(find.text('Runde beenden'), findsNothing);
    await tester.tap(find.text('Selbst weiterspielen'));
    expect(server.connection!.backs, 1);
  });

  testWidgets('a break ends only on request, an absence by itself', (
    tester,
  ) async {
    begin();
    server
      ..state = newGame(FakeServer.config.withSeed(5))
      ..seat(0, away: true, ready: true);
    await open(tester);
    expect(server.connection!.backs, 0);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    server.seat(0, away: true, ready: true, missed: 3);
    await tester.tap(find.text('Anna, Ben'));
    await tester.pumpAndSettle();
    expect(server.connection!.backs, 1);
  });

  testWidgets('a lost connection is shown and loses no plan', (tester) async {
    begin();
    server.state = newGame(FakeServer.config.withSeed(5));
    final session = await open(tester);
    final home = session.view.ownStars.single.id;
    server.connection!
      ..online = false
      ..change();
    await tester.pumpAndSettle();
    expect(find.text('Keine Verbindung, neuer Versuch läuft'), findsOneWidget);
    session.give(SetProduction(home, Production.battery));
    server.connection!.online = true;
    // The server does not know the order yet.
    server.sendState();
    expect(session.commands, hasLength(1));
    // Now it does, and a second device had changed something.
    server.connection!.isSending = false;
    server.sendState([SetProduction(home, Production.bombers)]);
    expect(session.view.stars[home]!.production, Production.bombers);
    // Too late: the round is over, so the plan no longer counts.
    session.give(SetProduction(home, Production.upgrade));
    server.play();
    await tester.pumpAndSettle();
    expect(session.commands, isEmpty);
    expect(session.isReady, isFalse);

    server.connection!
      ..error = ServerError.replaced
      ..change();
    await tester.pumpAndSettle();
    expect(find.textContaining('auf einem anderen Gerät'), findsOneWidget);
  });

  testWidgets('open games can be joined from the list', (tester) async {
    begin();
    await OnlineStore(store).remember(testServer, 'Cleo');
    server.games.add(
      const OpenGame(
        id: 'x',
        seats: [SeatKind.human, SeatKind.forAll, SeatKind.computer],
        config: FakeServer.config,
        limitSeconds: 86400,
      ),
    );
    await openApp(tester, store);
    await tester.tap(find.text('Online spielen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Offene Spiele'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 Mensch · 1 frei'), findsOneWidget);
    expect(find.textContaining('1 Tag'), findsNothing);
    expect(find.text('Zeit je Runde: 24 Stunden'), findsOneWidget);
    await submit(tester, 'Beitreten');
    final (action, body) = server.requests.lastWhere((r) => r.$1 != 'status');
    expect((action, body['id'], body['name']), ('joinOpen', 'x', 'Cleo'));
    expect(find.text('Warten auf Mitspieler'), findsOneWidget);
  });

  group('a scanned code', () {
    const channel = MethodChannel('turn_frame/scanner');

    /// Opens the page for joining and scans [text].
    Future<void> scan(WidgetTester tester, String text, {String? name}) async {
      begin();
      if (name != null) await OnlineStore(store).remember(testServer, name);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (_) async => text,
      );
      await openApp(tester, store);
      await tester.tap(find.text('Online spielen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mit Code beitreten'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('QR-Code scannen'));
      await tester.pumpAndSettle();
    }

    testWidgets('joins at once if the name is known', (tester) async {
      await scan(tester, '${GameLink.join(testServer, 'ABC234')}', name: 'Ben');
      expect(server.requests.map((r) => r.$1), contains(endsWith('join')));
    });

    testWidgets('is filled in if the name is missing', (tester) async {
      await scan(tester, '${GameLink.join(testServer, 'ABC234')}');
      expect(find.text('ABC234'), findsOneWidget);
      expect(
        server.requests.map((r) => r.$1),
        isNot(contains(endsWith('join'))),
      );
    });

    testWidgets('for a seat asks before it moves here', (tester) async {
      await scan(tester, '${GameLink.ticket(testServer, 'x' * 32)}');
      expect(await OnlineStore(store).tickets(), isEmpty);
      expect(find.byType(TicketScreen), findsOneWidget);
    });

    testWidgets('of something else is explained', (tester) async {
      await scan(tester, 'https://example.org/');
      expect(find.textContaining('gehört zu keinem Spiel'), findsOneWidget);
    });
  });

  testWidgets('links lead to the right page', (tester) async {
    begin();
    tester.platformDispatcher.defaultRouteNameTestValue = '/join/ABC234';
    addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
    await tester.pumpWidget(WrsApp(store: store, locale: const Locale('en')));
    await tester.pumpAndSettle();
    expect(find.text('ABC234'), findsOneWidget);
    expect(find.text('Join with a code'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('New game'), findsOneWidget);
  });
}
