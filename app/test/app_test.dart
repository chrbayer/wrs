import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wrs_app/screens/game_screen.dart';
import 'package:wrs_app/session/game_session.dart';
import 'package:wrs_app/session/save_store.dart';
import 'package:wrs_core/wrs_core.dart';

import 'helpers.dart';

void main() {
  late MemoryStorage storage;
  late SaveStore store;

  /// Has to happen inside of a test, as its clock is not the real one.
  void begin() => store = SaveStore(storage = MemoryStorage());

  Future<LocalSession> openSaved(
    WidgetTester tester, {
    Size size = const Size(400, 800),
    String language = 'de',
  }) async {
    begin();
    await store.save(newSession());
    await openApp(tester, store, size: size, language: language);
    await tester.tap(find.byIcon(Icons.play_arrow));
    await tester.pumpAndSettle();
    return tester.widget<GameScreen>(find.byType(GameScreen)).session;
  }

  /// The own star and the closest other one.
  (int, int) pair(LocalSession s) {
    final home = s.view.ownStars.first;
    final others =
        [
          for (final o in s.view.stars.values)
            if (o.id != home.id) o,
        ]..sort(
          (a, b) => home.distanceSquared(a).compareTo(home.distanceSquared(b)),
        );
    return (home.id, others.first.id);
  }

  testWidgets('a new game starts and is kept', (tester) async {
    begin();
    await openApp(tester, store);
    expect(find.text('Noch keine Spiele.'), findsOneWidget);
    await tester.tap(find.text('Neues Spiel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('3'));
    await tester.tap(find.text('Klein'));
    await tester.tap(find.text('Eroberung'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Spiel starten'));
    await tester.pumpAndSettle();
    final view = mapOf(tester).view;
    expect(view.config.players, 4);
    expect(view.config.size, GalaxySize.small);
    expect(view.config.victory, Victory.conquest);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Runde 1 · 4 Spieler · Klein'), findsOneWidget);
  });

  testWidgets('ships are sent, taken back and sent again', (tester) async {
    final session = await openSaved(tester);
    final (home, other) = pair(session);
    final ships = session.view.stars[home]!.force!.total;
    await tapStar(tester, home);
    expect(find.text('Schiffe bauen'), findsOneWidget);
    await tapStar(tester, other);
    expect(find.text('Schicken: $ships'), findsOneWidget);
    expect(find.textContaining('% Chance'), findsOneWidget);
    // The font of the tests is wider than the real one.
    await tester.ensureVisible(find.text('Hälfte'));
    await tester.tap(find.text('Hälfte'));
    await tester.pump();
    await tester.tap(find.text('Schicken: ${ships ~/ 2}'));
    await tester.pumpAndSettle();
    expect(session.view.stars[home]!.force!.total, ships - ships ~/ 2);
    expect(session.view.ownFleets, hasLength(1));
    await tester.ensureVisible(find.text('Zurücknehmen'));
    await tester.tap(find.text('Zurücknehmen'));
    await tester.pumpAndSettle();
    expect(session.view.stars[home]!.force!.total, ships);
    expect(session.commands, isEmpty);
  });

  testWidgets('a round is played and what is planned survives a restart', (
    tester,
  ) async {
    final session = await openSaved(tester);
    final (home, other) = pair(session);
    session.give(SetProduction(home, Production.upgrade));
    session.give(SendFleet(home, other, const Force(fighters: 9)));
    await tester.pumpAndSettle();
    final again = (await store.load('test'))!;
    expect(again.commands, hasLength(2));
    expect(jsonEncode(again.view.toJson()), jsonEncode(session.view.toJson()));
    await tester.tap(find.text('Runde beenden'));
    await tester.pumpAndSettle();
    expect(session.view.round, 2);
    expect(session.commands, isEmpty);
    expect((await store.load('test'))!.view.round, 2);
  });

  testWidgets('plays to the end without errors', (tester) async {
    for (final size in [const Size(360, 640), const Size(1280, 720)]) {
      final session = await openSaved(tester, size: size, language: 'en');
      var reports = 0;
      for (var i = 0; i < 300 && !session.isOver; i++) {
        // Everything goes to the closest star of somebody else.
        for (final own in session.view.ownStars.toList()) {
          final others =
              [
                for (final o in session.view.stars.values)
                  if (o.owner != session.view.player) o,
              ]..sort(
                (a, b) =>
                    own.distanceSquared(a).compareTo(own.distanceSquared(b)),
              );
          if (own.force!.total > 15 && others.isNotEmpty) {
            session.give(SendFleet(own.id, others.first.id, own.force!));
          }
        }
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
        await tester.pumpAndSettle();
        if (session.isOver) break;
        if (find.byTooltip('Close').evaluate().isNotEmpty) {
          reports++;
          await tester.tap(find.byTooltip('Close'));
          await tester.pumpAndSettle();
        }
      }
      expect(session.isOver, isTrue);
      expect(reports, greaterThan(0));
      await tester.tap(find.text('Main menu').last);
      await tester.pumpAndSettle();
      expect(find.text('Finished'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(storage.values, isEmpty);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a report leads to its star', (tester) async {
    final session = await openSaved(tester);
    final (home, other) = pair(session);
    session.give(SendFleet(home, other, session.view.stars[home]!.force!));
    while (!session.report.any((e) => e is Battle)) {
      await tester.tap(find.text('Runde beenden'));
      await tester.pumpAndSettle();
    }
    final name = session.view.stars[other]!.name;
    await tester.tap(find.text('Kampf um $name'));
    await tester.pumpAndSettle();
    expect(mapOf(tester).selected, other);
  });

  testWidgets('the map zooms, moves and shows everything again', (
    tester,
  ) async {
    final session = await openSaved(tester);
    final camera = mapOf(tester).camera;
    final start = camera.scale;
    final middle = tester.getCenter(find.byWidget(mapOf(tester)));
    final mouse = TestPointer(1, PointerDeviceKind.mouse)..hover(middle);
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, -400)));
    await tester.pumpAndSettle();
    expect(camera.scale, greaterThan(start * 1.5));
    final star = session.view.ownStars.first;
    final before = camera.toScreen(star.x, star.y);
    await tester.dragFrom(middle, const Offset(0, 80));
    await tester.pumpAndSettle();
    expect(camera.toScreen(star.x, star.y), isNot(before));
    await tester.tap(find.byIcon(Icons.zoom_out_map));
    await tester.pumpAndSettle();
    expect(camera.scale, start);
  });

  testWidgets('a damaged game is no reason to crash', (tester) async {
    begin();
    await store.save(newSession());
    storage.values['game.test'] = '{"id":';
    storage.values['info.other'] = 'nonsense';
    await openApp(tester, store);
    await tester.tap(find.byIcon(Icons.play_arrow));
    await tester.pumpAndSettle();
    expect(find.text('Dieser Spielstand ist nicht lesbar.'), findsOneWidget);
  });
}
