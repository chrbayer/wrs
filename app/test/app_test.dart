import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:turn_frame_app/turn_frame_app.dart'
    show openTextFile, saveTextFile;
import 'package:wrs_app/online/online_store.dart';
import 'package:wrs_app/session/backup.dart';
import 'package:wrs_app/l10n/app_localizations.dart';
import 'package:wrs_app/map/overview.dart';
import 'package:wrs_app/screens/game_screen.dart';
import 'package:wrs_app/screens/manual_pictures.dart';
import 'package:wrs_app/screens/manual_screen.dart';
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
    return localSession(tester);
  }

  testWidgets('light, dark or as the device', (tester) async {
    begin();
    await openApp(tester, store);
    Brightness now() =>
        Theme.of(tester.element(find.byType(Scaffold).first)).brightness;
    expect(now(), Brightness.dark);
    await tester.scrollUntilVisible(find.text('Einstellungen'), 100);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Einstellungen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hell'));
    await tester.pumpAndSettle();
    expect(now(), Brightness.light);
    expect(storage.values['setting.look'], 'light');
    await tester.tap(find.text('System'));
    await tester.pumpAndSettle();
    for (final b in Brightness.values) {
      tester.platformDispatcher.platformBrightnessTestValue = b;
      await tester.pumpAndSettle();
      expect(now(), b);
    }
    tester.platformDispatcher.clearPlatformBrightnessTestValue();
  });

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

  /// A place on the map without a star.
  Offset emptyPlace(WidgetTester tester) {
    final area = tester.getRect(find.byWidget(mapOf(tester))).deflate(20);
    final stars = [
      for (final id in mapOf(tester).view.stars.keys) placeOf(tester, id),
    ];
    for (var y = area.top; y < area.bottom; y += 10) {
      for (var x = area.left; x < area.right; x += 10) {
        final at = Offset(x, y);
        if (stars.every((s) => (s - at).distance > 60)) return at;
      }
    }
    throw StateError('no empty place');
  }

  testWidgets('a new game starts and is kept', (tester) async {
    begin();
    await openApp(tester, store);
    expect(find.text('Noch keine Spiele.'), findsOneWidget);
    await tester.tap(find.text('Neues Spiel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('4'));
    await tester.pump();
    await tester.tap(find.text('Klein'));
    await tester.pump();
    await tester.tap(find.text('Eroberung'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Spiel starten'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Spiel starten'));
    await tester.pumpAndSettle();
    final view = mapOf(tester).view;
    expect(view.config.players, 4);
    expect(view.config.size, GalaxySize.small);
    expect(view.config.victory, Victory.conquest);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(
      find.widgetWithText(Card, 'Du, Computer 1, Computer 2, Computer 3'),
      findsOneWidget,
    );

    // The next one begins with the same settings.
    await tester.tap(find.text('Neues Spiel'));
    await tester.pumpAndSettle();
    bool isChosen(String name) => tester
        .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, name))
        .selected;
    expect(isChosen('4'), isTrue);
    expect(isChosen('Klein'), isTrue);
    expect(isChosen('Eroberung'), isTrue);
  });

  testWidgets('ships are sent, taken back and sent again', (tester) async {
    final session = await openSaved(tester);
    final (home, other) = pair(session);
    final ships = session.view.stars[home]!.force!.total;
    await tapStar(tester, home);
    expect(find.text('Jäger'), findsOneWidget);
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

  testWidgets('a star sends its ships in every round', (tester) async {
    begin();
    final fresh = newSession();
    final (home, other) = pair(fresh);
    await store.save(
      changed(
        fresh,
        (s) => s['id'] == other
            ? {
                'owner': 0,
                'force': {'fighters': 0, 'bombers': 0},
              }
            : null,
      ),
    );
    await openApp(tester, store);
    await tester.tap(find.byIcon(Icons.play_arrow));
    await tester.pumpAndSettle();
    final session = localSession(tester);
    final ships = session.view.stars[home]!.force!.fighters;
    await tapStar(tester, home);
    await tapStar(tester, other);
    await tester.ensureVisible(find.text('Hälfte'));
    await tester.tap(find.text('Hälfte'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Jede Runde'));
    await tester.tap(find.text('Jede Runde'));
    await tester.pumpAndSettle();
    final keep = ships - ships ~/ 2;
    expect(session.view.stars[home]!.transfer!.keep, keep);
    expect(find.textContaining('hier bleiben: $keep Jäger'), findsOneWidget);
    await session.endRound();
    await tester.pumpAndSettle();
    expect(session.view.ownFleets.first.force.fighters, ships ~/ 2);
    await tester.ensureVisible(find.text('Beenden'));
    await tester.tap(find.text('Beenden'));
    await tester.pumpAndSettle();
    expect(session.view.stars[home]!.transfer, isNull);
  });

  testWidgets('places are given to humans and computers', (tester) async {
    begin();
    await openApp(tester, store);
    await tester.tap(find.text('Neues Spiel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('3'));
    await tester.pumpAndSettle();
    for (final (place, name) in [(0, 'Mensch'), (1, 'Festung')]) {
      await tester.tap(find.byType(DropdownButton<Seat?>).at(place));
      await tester.pumpAndSettle();
      await tester.tap(find.text(name).last);
      await tester.pumpAndSettle();
    }
    await tester.scrollUntilVisible(
      find.text('Spiel starten'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Spiel starten'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Spiel starten'));
    await tester.pumpAndSettle();
    final session = localSession(tester);
    expect(session.seats, [Seat.human, Seat.human, Seat.fortress]);
    expect(find.text('Spieler 1 ist an der Reihe'), findsOneWidget);
  });

  testWidgets('players on one device have names', (tester) async {
    begin();
    await openApp(tester, store, size: const Size(400, 1600));
    await tester.tap(find.text('Neues Spiel'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButton<Seat?>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mensch').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, ' Anna ');
    expect(find.text('Spieler 2'), findsOneWidget);
    await tester.tap(find.text('Spiel starten'));
    await tester.pumpAndSettle();
    expect(find.text('Anna ist an der Reihe'), findsOneWidget);
    final session = localSession(tester);
    expect(session.names, ['Anna', '']);
    expect(session.again(id: 'x', seed: 1).names, session.names);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(Card, 'Anna, Spieler 2'), findsOneWidget);
    expect((await store.load(session.id))!.names, session.names);
    // The next game begins with the same players.
    await tester.tap(find.text('Neues Spiel'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Anna'), findsOneWidget);
    // Somebody alone is still called "you" during the game.
    await tester.tap(find.byType(DropdownButton<Seat?>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ausgewogen').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Spiel starten'));
    await tester.pumpAndSettle();
    expect(localSession(tester).players.isMe(0), isTrue);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(Card, 'Anna, Computer 1'), findsOneWidget);
  });

  testWidgets('two humans pass the device on', (tester) async {
    begin();
    await store.save(newSession(humans: 2));
    await openApp(tester, store);
    await tester.tap(find.byIcon(Icons.play_arrow));
    await tester.pumpAndSettle();
    final session = localSession(tester);
    expect(find.text('Spieler 1 ist an der Reihe'), findsOneWidget);
    expect(find.byType(Slider), findsNothing);
    expect(find.text('Runde beenden'), findsNothing);
    await tester.tap(find.text('Los geht’s'));
    await tester.pumpAndSettle();
    final (home, other) = pair(session);
    await tapStar(tester, home);
    await tapStar(tester, other, times: 2);
    expect(session.commands, hasLength(1));
    await tester.tap(find.text('Runde beenden'));
    await tester.pumpAndSettle();
    expect(find.text('Spieler 2 ist an der Reihe'), findsOneWidget);
    expect(session.view.round, 1);
    expect(session.view.ownFleets, isEmpty);

    // What the first one has ordered survives a restart.
    final loaded = (await store.load('test'))!;
    expect(loaded.waits, isTrue);
    expect(jsonEncode(loaded.toJson()), jsonEncode(session.toJson()));

    await tester.tap(find.text('Los geht’s'));
    await tester.pumpAndSettle();
    expect(mapOf(tester).selected, isNull);
    await tester.tap(find.text('Runde beenden'));
    await tester.pumpAndSettle();
    expect(find.text('Spieler 1 ist an der Reihe'), findsOneWidget);
    expect(session.view.round, 2);
    expect(session.view.ownFleets, hasLength(1));
  });

  testWidgets('a beaten human is left out, the others go on', (tester) async {
    final all = changed(
      newSession(humans: 3),
      (s) => s['owner'] == 1 ? {'owner': 0} : null,
    );
    all.takeOverDevice();
    for (final next in [1, 2, 0, 2, 0]) {
      await all.endRound();
      expect(all.view.player, next);
      expect(all.waits, isTrue);
      expect(all.isOver, isFalse);
      all.takeOverDevice();
    }
  });

  testWidgets('an alliance is offered, made, used and ended', (tester) async {
    begin();
    await store.save(newSession(humans: 2));
    await openApp(tester, store);
    await tester.tap(find.byIcon(Icons.play_arrow));
    await tester.pumpAndSettle();
    final session = localSession(tester);
    Future<void> press(Finder what) async {
      await tester.ensureVisible(what);
      await tester.tap(what);
      await tester.pumpAndSettle();
    }

    final close = find.byIcon(Icons.close);
    Future<void> next() async {
      await press(find.text('Runde beenden'));
      await press(find.text('Los geht’s'));
      if (close.evaluate().isNotEmpty) await press(close);
    }

    final pacts = find.byIcon(Icons.handshake_outlined);
    await press(find.text('Los geht’s'));
    await press(pacts);
    await press(find.text('Bündnis anbieten').first);
    expect(find.textContaining('Dein Angebot geht'), findsOneWidget);
    await press(find.text('Zurücknehmen'));
    expect(session.commands, isEmpty);
    await press(find.text('Bündnis anbieten').first);
    await press(close);
    await next();
    await next();
    await next();
    // The second player has got the offer.
    expect(session.view.player, 1);
    expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isTrue);
    await press(pacts);
    await press(find.text('Annehmen'));
    await press(close);
    await next();
    expect(session.view.player, 0);
    expect(session.view.partner, 1);
    await press(pacts);
    expect(find.textContaining('mit geteilter Sicht'), findsOneWidget);
    await press(close);
    final from = session.view.ownStars.first;
    final to = session.view.stars.values.firstWhere((s) => s.owner == 1);
    await tapStar(tester, from.id);
    await tapStar(tester, to.id);
    expect(find.textContaining('Verbündet'), findsOneWidget);
    expect(find.textContaining('Chance'), findsNothing);
    await press(find.textContaining('Schenken: '));
    await press(pacts);
    await press(find.text('Kündigen'));
    expect(find.textContaining('endet mit Runde'), findsOneWidget);
    await press(close);
    for (var i = 0; i < 3; i++) {
      await next();
    }
    expect(session.report.whereType<Gift>(), hasLength(1));
    expect(session.report.whereType<PactNews>(), hasLength(1));
    await next();
    expect(session.view.pact!.ends, isNotNull);
  });

  testWidgets('the pictures of the manual fit, also with large texts', (
    tester,
  ) async {
    for (final (width, scale, basic) in [
      (320.0, 1.0, false),
      (360.0, 2.0, false),
      (900.0, 1.0, true),
    ]) {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = Size(width, 700);
      addTearDown(tester.view.reset);
      for (final chapter in Chapter.values) {
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('de'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: MediaQuery(
              data: MediaQueryData(
                size: Size(width, 700),
                textScaler: TextScaler.linear(scale),
              ),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: ManualPicture(chapter, basic: basic),
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull, reason: '$chapter $width');
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  test('the example of the manual shows what bombers are good for', () {
    const there = Force(fighters: 20);
    final fighters = winChance(const Force(fighters: 36), there, batteries: 4);
    final mixed = winChance(
      const Force(fighters: 20, bombers: 8),
      there,
      batteries: 4,
    );
    expect(mixed, greaterThan(fighters + 50));
  });

  testWidgets('the manual has all chapters in both languages', (tester) async {
    for (final (language, manual) in [('de', 'Anleitung'), ('en', 'Manual')]) {
      begin();
      await openApp(tester, store, language: language);
      await tester.scrollUntilVisible(find.text(manual), 100);
      await tester.ensureVisible(find.text(manual));
      await tester.pumpAndSettle();
      await tester.tap(find.text(manual));
      await tester.pumpAndSettle();
      final l = AppLocalizations.of(tester.element(find.byType(ManualScreen)));
      for (final (_, title, text) in ManualScreen.chapters(l)) {
        await tester.ensureVisible(find.text(title));
        await tester.pumpAndSettle();
        await tester.tap(find.text(title));
        await tester.pumpAndSettle();
        expect(find.text(text), findsOneWidget);
        expect(text, isNot(contains('{')));
        await tester.ensureVisible(find.text(title));
        await tester.pumpAndSettle();
        await tester.tap(find.text(title));
        await tester.pumpAndSettle();
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the basic rules offer only what they have', (tester) async {
    begin();
    await openApp(tester, store, size: const Size(400, 1600));
    await tester.tap(find.text('Neues Spiel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('3'));
    await tester.pumpAndSettle();
    expect(find.text('Aufstände'), findsOneWidget);
    expect(find.text('Bündnisse'), findsOneWidget);
    await tester.tap(find.byType(DropdownButton<Seat?>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Festung').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Basis'));
    await tester.pumpAndSettle();
    expect(find.text('Aufstände'), findsNothing);
    expect(find.text('Bündnisse'), findsNothing);
    // A fortress without batteries is nothing special.
    await tester.tap(find.byType(DropdownButton<Seat?>).first);
    await tester.pumpAndSettle();
    expect(find.text('Festung'), findsNothing);
    await tester.tap(find.text('Ausgewogen').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Spiel starten'));
    await tester.pumpAndSettle();

    final view = localSession(tester).view;
    expect(view.config.rules, RuleSet.basic);
    expect(view.config.fog, isFalse);
    expect(view.stars.values.every((s) => s.force != null), isTrue);
    await tapStar(tester, view.ownStars.first.id);
    expect(find.text('Jäger'), findsOneWidget);
    expect(find.text('Ausbau'), findsOneWidget);
    expect(find.text('Bomber'), findsNothing);
    expect(find.text('Batterie'), findsNothing);

    final l = AppLocalizations.of(tester.element(find.byType(GameScreen)));
    final chapters = ManualScreen.chapters(l, view.config);
    expect(
      [for (final (c, _, _) in chapters) c],
      isNot(
        anyOf(
          contains(Chapter.bombers),
          contains(Chapter.fog),
          contains(Chapter.uprisings),
          contains(Chapter.pacts),
        ),
      ),
    );
    for (final (chapter, _, text) in chapters) {
      if (chapter == Chapter.rules) continue;
      expect(
        text,
        isNot(matches('Bomber|Batterie|müde|Aufst|Bündnis|Festung|Nebel')),
        reason: '$chapter',
      );
    }
  });

  testWidgets('bombers are sent apart from fighters', (tester) async {
    begin();
    await store.save(
      changed(
        newSession(),
        (s) => s['owner'] == 0
            ? {
                'force': {'fighters': 20, 'bombers': 6},
                'batteries': 3,
              }
            : null,
      ),
    );
    await openApp(tester, store);
    await tester.tap(find.byIcon(Icons.play_arrow));
    await tester.pumpAndSettle();
    final session = localSession(tester);
    final (home, other) = pair(session);
    await tapStar(tester, home);
    expect(find.textContaining('20 Jäger, 6 Bomber'), findsOneWidget);
    expect(find.textContaining('3 Batterien'), findsOneWidget);
    await tester.tap(find.text('Batterie'));
    await tester.pumpAndSettle();
    expect(find.text('Batterie 4 in 4 Runden'), findsOneWidget);
    await tester.tap(find.text('Bomber'));
    await tester.pumpAndSettle();
    expect(find.text('3 Bomber in 2 Runden'), findsOneWidget);
    await tapStar(tester, other);
    expect(find.text('Schicken: 20+6'), findsOneWidget);
    // No bombers: drag their slider all the way to the left.
    final sliders = find.byType(Slider);
    expect(sliders, findsNWidgets(2));
    await tester.ensureVisible(sliders.last);
    await tester.drag(sliders.last, const Offset(-400, 0));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Schicken: 20'));
    await tester.tap(find.text('Schicken: 20'));
    await tester.pumpAndSettle();
    expect(session.view.ownFleets.single.force, const Force(fighters: 20));
    expect(session.view.stars[home]!.force, const Force(bombers: 6));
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
      await tester.ensureVisible(find.text('Main menu').last);
      await tester.tap(find.text('Main menu').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('Finished · '), findsOneWidget);
      await tester.ensureVisible(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      // Only how it ended is kept.
      expect(storage.values.keys, ['career.test']);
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
    await tester.tap(find.byTooltip('Einzelheiten').first);
    await tester.pumpAndSettle();
    expect(find.text('Im Kampf verloren'), findsOneWidget);
    expect(find.text('Angreifer: Du'), findsOneWidget);
    await tester.ensureVisible(find.text('Kampf um $name'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kampf um $name'));
    await tester.pumpAndSettle();
    expect(mapOf(tester).selected, other);
  });

  testWidgets('an uprising is announced and reported', (tester) async {
    begin();
    await store.save(
      changed(newSession(), (s) => s['owner'] == null ? {'owner': 0} : null),
    );
    await openApp(tester, store);
    await tester.tap(find.byIcon(Icons.play_arrow));
    await tester.pumpAndSettle();
    final session = localSession(tester);
    expect(find.text('Aufstandsgefahr'), findsOneWidget);
    final star = session.view.ownStars.firstWhere((s) => s.unrest > 0);
    await tapStar(tester, star.id);
    expect(
      find.textContaining(RegExp(r'Aufstandsgefahr: \d+ % je Runde')),
      findsOneWidget,
    );
    while (!session.report.any((e) => e is Uprising)) {
      expect(session.isOver, isFalse);
      await session.endRound();
    }
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.article_outlined));
    await tester.pumpAndSettle();
    final event = session.report.whereType<Uprising>().first;
    final entry = find.text(
      'Aufstand auf ${session.view.stars[event.star]!.name}',
    );
    await tester.scrollUntilVisible(
      entry,
      60,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(mapOf(tester).selected, event.star);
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
    // The button shows the whole map, so there is nothing left to move.
    await tester.tap(find.byIcon(Icons.zoom_out_map));
    await tester.pumpAndSettle();
    expect(camera.scale, lessThan(start));
    expect(camera.overviewSize.isEmpty, isTrue);
    final whole = camera.visible;
    expect(whole.contains(Offset.zero), isTrue);
    expect(whole.contains(camera.map.bottomRight(Offset.zero)), isTrue);
    await tester.dragFrom(middle, const Offset(60, 80));
    await tester.pumpAndSettle();
    expect(camera.visible, whole);
    // Twice on empty space shows the known stars as large as at the start.
    final empty = emptyPlace(tester);
    await tester.tapAt(empty);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tapAt(empty);
    await settle(tester);
    expect(camera.scale, start);
  });

  testWidgets('a finger selects, aims and sends all', (tester) async {
    final session = await openSaved(tester);
    final (home, other) = pair(session);
    await tapStar(tester, home);
    expect(mapOf(tester).selected, home);
    await tapStar(tester, home);
    expect(mapOf(tester).selected, isNull);
    await tapStar(tester, home, times: 2);
    expect(mapOf(tester).selected, home);
    await tapStar(tester, other);
    expect(mapOf(tester).target, other);
    await tapStar(tester, other);
    expect(mapOf(tester).target, isNull);
    expect(mapOf(tester).selected, home);
    // The target may already be chosen or not.
    for (final chosen in [false, true]) {
      if (chosen) await tapStar(tester, other);
      await tapStar(tester, other, times: 2);
      expect(session.view.stars[home]!.force!.isEmpty, isTrue);
      expect(session.commands, hasLength(1));
      expect(mapOf(tester).target, isNull);
      session.takeBack(session.commands.single);
      await tester.pumpAndSettle();
    }
    await tester.longPressAt(placeOf(tester, other));
    await settle(tester);
    expect(mapOf(tester).selected, other);
    await tester.tapAt(emptyPlace(tester));
    await settle(tester);
    expect(mapOf(tester).selected, isNull);
  });

  testWidgets('the mouse selects left and sends right', (tester) async {
    final session = await openSaved(tester, size: const Size(1280, 720));
    final (home, other) = pair(session);
    Future<void> click(int star, {bool right = false, int times = 1}) =>
        clickAt(tester, placeOf(tester, star), right: right, times: times);
    // Without a selection there is nowhere to send from.
    await click(other, right: true, times: 2);
    expect(mapOf(tester).selected, isNull);
    await click(home);
    expect(find.textContaining('Klicke rechts'), findsOneWidget);
    await click(other);
    expect(mapOf(tester).selected, other);
    expect(mapOf(tester).target, isNull);
    await click(other);
    expect(mapOf(tester).selected, isNull);
    await click(home, times: 2);
    expect(mapOf(tester).selected, home);
    await click(other, right: true);
    expect(mapOf(tester).target, other);
    await click(other, right: true);
    expect(mapOf(tester).target, isNull);
    await click(other, right: true);
    final empty = emptyPlace(tester);
    await clickAt(tester, empty, right: true);
    expect(mapOf(tester).target, isNull);
    await clickAt(tester, empty, right: true);
    expect(mapOf(tester).selected, home);
    expect(session.commands, isEmpty);
    await click(other, right: true, times: 2);
    expect(session.view.stars[home]!.force!.isEmpty, isTrue);
    expect(session.view.ownFleets.single.to, other);
  });

  testWidgets('escape steps back and leaves at last', (tester) async {
    final session = await openSaved(tester);
    final (home, other) = pair(session);
    Future<void> escape() async {
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
    }

    await tapStar(tester, home);
    await tapStar(tester, other);
    // A button that had the focus and is gone must not swallow the key.
    await tester.ensureVisible(find.byIcon(Icons.send));
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();
    await tapStar(tester, other);
    expect(mapOf(tester).selected, other);
    await escape();
    expect(mapOf(tester).selected, isNull);
    expect(find.byType(GameScreen), findsOneWidget);
    await escape();
    expect(find.byType(GameScreen), findsNothing);
  });

  testWidgets('the mouse shows a star without a click', (tester) async {
    final session = await openSaved(tester, size: const Size(1280, 720));
    final (home, other) = pair(session);
    await tapStar(tester, home);
    final name = session.view.stars[other]!.name;
    expect(find.text(name), findsNothing);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: emptyPlace(tester));
    await mouse.moveTo(placeOf(tester, other));
    await tester.pumpAndSettle();
    expect(find.text(name), findsOneWidget);
    expect(find.textContaining('unterwegs'), findsOneWidget);
    await mouse.moveTo(emptyPlace(tester));
    await tester.pumpAndSettle();
    expect(find.text(name), findsNothing);
    await mouse.removePointer();
    // The middle button moves the map and does nothing else.
    final before = placeOf(tester, home);
    final drag = await tester.startGesture(
      emptyPlace(tester),
      kind: PointerDeviceKind.mouse,
      buttons: kMiddleMouseButton,
    );
    await drag.moveBy(const Offset(40, 0));
    await drag.up();
    await tester.pumpAndSettle();
    expect(placeOf(tester, home), isNot(before));
    expect(mapOf(tester).selected, home);
  });

  testWidgets('the overview moves the map and can be hidden', (tester) async {
    for (final size in [
      const Size(360, 640),
      const Size(400, 800),
      const Size(800, 360),
      const Size(1280, 720),
    ]) {
      final session = await openSaved(tester, size: size);
      final camera = mapOf(tester).camera;
      final overview = find.byType(Overview);
      expect(camera.overviewSize.isEmpty, isFalse, reason: '$size');
      // Every star can be brought out from under it, however near it is.
      for (final factor in [1.0, 1.5, 3.0]) {
        camera.zoom(factor, Offset.zero);
        await tester.pumpAndSettle();
        if (camera.overviewSize.isEmpty) continue;
        // The frame keeps its size up to all four edges.
        final frame = camera.overviewFrame.size;
        for (final to in const [
          Offset(-9999, 0),
          Offset(9999, 0),
          Offset(0, -9999),
          Offset(0, 9999),
        ]) {
          camera.moveTo(to);
          final now = camera.overviewFrame;
          expect(now.width, moreOrLessEquals(frame.width));
          expect(now.height, moreOrLessEquals(frame.height));
          final all = (Offset.zero & camera.overviewSize).inflate(0.01);
          expect(all.contains(now.topLeft), isTrue);
          expect(all.contains(now.bottomRight), isTrue);
        }
        for (final s in session.view.stars.values) {
          camera.moveTo(camera.map.bottomRight(Offset.zero));
          await tester.pump();
          final at = placeOf(tester, s.id);
          expect(tester.getRect(overview).contains(at), isFalse);
        }
      }
      final area = tester.getRect(overview);
      await tester.tapAt(area.topLeft + const Offset(3, 3));
      await settle(tester);
      final before = camera.visible.center;
      await tester.dragFrom(area.center, const Offset(10, 20));
      await tester.pumpAndSettle();
      expect(camera.visible.center, isNot(before));
      expect(mapOf(tester).selected, isNull);
      // Twice on empty space shows all stars again.
      final scale = (camera..zoom(2, Offset.zero)).scale;
      await tester.pumpAndSettle();
      final empty = emptyPlace(tester);
      await tester.tapAt(empty);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tapAt(empty);
      await settle(tester);
      expect(camera.scale, isNot(scale));
      for (final s in session.view.stars.values) {
        expect(tester.getRect(overview).contains(placeOf(tester, s.id)), false);
      }
      await tester.tap(find.byType(PopupMenuButton<void>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Einstellungen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Übersichtskarte'));
      await tester.pumpAndSettle();
      expect(camera.overviewSize.isEmpty, isTrue);
      // The same name as in the versions before.
      expect(storage.values['setting.overview'], 'off');
      await tester.pumpWidget(const SizedBox());
    }
  });

  test('a backup brings back games, but never an older state', () async {
    begin();
    await store.save(newSession());
    final text = await backupOf(OnlineStore(store)).write();
    expect(await backupOf(OnlineStore(store)).read(text), 0);

    final session = (await store.load('test'))!;
    await session.endRound();
    await store.save(session);
    expect(await backupOf(OnlineStore(store)).read(text), 0);
    expect((await store.load('test'))!.view.round, 2);

    await store.delete('test');
    expect(await backupOf(OnlineStore(store)).read(text), 1);
    expect((await store.load('test'))!.view.round, 1);
    expect((await store.list()).single.round, 1);

    // A damaged game does not keep the others from coming.
    final data = jsonDecode(text) as Map<String, dynamic>;
    (data['games'] as List).insert(0, {'info': 1, 'game': null});
    begin();
    final fresh = backupOf(OnlineStore(store));
    expect(await fresh.read(jsonEncode(data)), 1);
  });

  testWidgets('games are saved into a file and read again', (tester) async {
    final save = saveTextFile, open = openTextFile;
    addTearDown(() {
      saveTextFile = save;
      openTextFile = open;
    });
    String? file;
    saveTextFile = (_, text) async {
      file = text;
      return true;
    };
    openTextFile = () async => file;
    begin();
    await store.save(newSession());
    await openApp(tester, store);
    Future<void> tap(String text) async {
      await tester.scrollUntilVisible(find.text(text), 100);
      await tester.ensureVisible(find.text(text));
      await tester.pumpAndSettle();
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await tap('Spiele sichern');
    expect(file, isNotNull);
    await store.delete('test');
    await tap('Sicherung einlesen');
    expect(find.text('1 Spiel übernommen.'), findsOneWidget);
    expect(
      find.widgetWithText(Card, 'Du, Computer 1, Computer 2'),
      findsOneWidget,
    );
  });

  testWidgets('a saved game says what it is, also an old one', (tester) async {
    begin();
    await store.save(newSession());
    final info = jsonDecode(storage.values['info.test']!) as Map;
    storage.values['info.old'] = jsonEncode(
      {...info, 'id': 'old'}
        ..remove('seats')
        ..remove('rules'),
    );
    await openApp(tester, store);
    await tester.scrollUntilVisible(find.text('3 Spieler'), 100);
    expect(find.textContaining('Standard · Mittel · Runde 1 · '), findsOne);
    expect(
      find.text('Du, Computer 1, Computer 2 · Runde 1', skipOffstage: false),
      findsOne,
    );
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
