import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:turn_frame_app/turn_frame_app.dart'
    show AwardStrip, OnlineTicket;
import 'package:wrs_ai/wrs_ai.dart';
import 'package:wrs_app/online/online_store.dart';
import 'package:wrs_app/l10n/app_localizations.dart';
import 'package:wrs_app/screens/game_screen.dart';
import 'package:wrs_app/screens/manual_screen.dart';
import 'package:wrs_app/session/campaign.dart';
import 'package:wrs_app/session/career.dart';
import 'package:wrs_app/session/game_session.dart';
import 'package:wrs_app/session/save_store.dart';
import 'package:wrs_app/session/training.dart';
import 'package:wrs_app/settings.dart';

import 'package:wrs_core/wrs_core.dart';
import 'package:wrs_protocol/client.dart';

import '../test/fake_server.dart';
import '../test/helpers.dart';

/// Not a test: draws the most important screens for looking at them.
///
///     flutter test tool/pictures_test.dart
///     flutter test tool/pictures_test.dart --dart-define=look=light
///
/// The pictures are written to build/agent/bilder in the main folder.
void main() {
  final target = Directory('../build/agent/bilder')
    ..createSync(recursive: true);

  setUpAll(loadFonts);

  const chosen = String.fromEnvironment('look');
  SaveStore newStore() {
    final store = SaveStore(MemoryStorage());
    if (chosen.isNotEmpty) store.settings.choose(appLook, chosen);
    return store;
  }

  Future<void> picture(WidgetTester tester, String name) async {
    final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
    await tester.runAsync(() async {
      final image = await layer.toImage(Offset.zero & tester.view.physicalSize);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File('${target.path}/${chosen.isEmpty ? '' : '$chosen-'}$name.png')
          .writeAsBytesSync(data!.buffer.asUint8List());
    });
  }

  for (final (name, size) in [
    ('handy', const Size(400, 800)),
    ('quer', const Size(1280, 720)),
  ]) {
    testWidgets(name, (tester) async {
      final store = newStore();
      final session = newSession();
      for (var i = 0; i < 14; i++) {
        computerCommands(session.view).forEach(session.give);
        await session.endRound();
      }
      await store.save(session);
      await openApp(tester, store, size: size);
      await picture(tester, '$name-start');
      for (final text in ['Einstellungen', 'Anleitung']) {
        await tester.scrollUntilVisible(find.text(text), 100);
        await tester.pumpAndSettle();
        if (text == 'Einstellungen') await picture(tester, '$name-start-unten');
        await tester.tap(find.text(text));
        await tester.pumpAndSettle();
        if (text == 'Anleitung') {
          await tester.tap(find.text('Produktion'));
          await tester.pumpAndSettle();
        }
        await picture(tester, '$name-${text.toLowerCase()}');
        if (text == 'Einstellungen') {
          await tester.tapAt(const Offset(5, 5));
        } else {
          await tester.tap(find.byType(BackButton));
        }
        await tester.pumpAndSettle();
      }
      await tester.drag(find.byType(ListView), const Offset(0, 900));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.play_arrow));
      await tester.pumpAndSettle();
      final view = mapOf(tester).view;
      final own = view.ownStars.reduce(
        (a, b) => a.force!.total >= b.force!.total ? a : b,
      );
      await tapStar(tester, own.id);
      await picture(tester, '$name-stern');
      final others =
          [
            for (final s in view.stars.values)
              if (s.owner != view.player) s,
          ]..sort(
            (a, b) => own.distanceSquared(a).compareTo(own.distanceSquared(b)),
          );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: placeOf(tester, others[2].id));
      await mouse.moveBy(const Offset(1, 0));
      await tester.pumpAndSettle();
      await picture(tester, '$name-maus');
      await mouse.removePointer();
      await tapStar(tester, others.first.id);
      await picture(tester, '$name-schicken');
      await tester.tap(find.byIcon(Icons.zoom_out_map));
      await tester.pumpAndSettle();
      await picture(tester, '$name-karte');
      await tester.tap(find.byIcon(Icons.article_outlined));
      await tester.pumpAndSettle();
      await picture(tester, '$name-bericht');
      final more = find.byTooltip('Einzelheiten');
      if (more.evaluate().isNotEmpty) {
        await tester.tap(more.first);
        await tester.pumpAndSettle();
        await picture(tester, '$name-kampfbericht');
      }
    });

    testWidgets('$name, manual', (tester) async {
      await openApp(tester, newStore(), size: size);
      await tester.scrollUntilVisible(find.text('Anleitung'), 100);
      await tester.tap(find.text('Anleitung'));
      await tester.pumpAndSettle();
      final l = AppLocalizations.of(tester.element(find.byType(ManualScreen)));
      for (final (chapter, title, _) in ManualScreen.chapters(l)) {
        final tile = find.widgetWithText(ExpansionTile, title);
        await tester.ensureVisible(tile);
        await tester.tap(tile);
        await tester.pumpAndSettle();
        await Scrollable.ensureVisible(tester.element(tile));
        await tester.pumpAndSettle();
        await picture(tester, '$name-anleitung-${chapter.name}');
        await tester.tap(find.byIcon(chapter.icon).first);
        await tester.pumpAndSettle();
      }
    });

    testWidgets('$name, the end', (tester) async {
      for (final won in [true, false]) {
        final store = newStore();
        final session = newSession();
        for (var i = 0; i < 40 && !session.isOver; i++) {
          computerCommands(session.view).forEach(session.give);
          await session.endRound();
        }
        final json = session.toJson();
        (json['state'] as Map<String, dynamic>)['winner'] = won ? 0 : 1;
        await store.save(LocalSession.fromJson(json));
        await openApp(tester, store, size: size);
        await tester.tap(find.textContaining('Beendet'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Ergebnis'));
        await tester.pumpAndSettle();
        await picture(tester, '$name-${won ? 'sieg' : 'niederlage'}');
        await tester.ensureVisible(find.text('Statistik'));
        await tester.tap(find.text('Statistik'));
        await tester.pumpAndSettle();
        await picture(tester, '$name-statistik');
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('$name, bombers', (tester) async {
      final store = newStore();
      await store.save(
        changed(
          busySession(8),
          (s) => s['owner'] == null
              ? null
              : {
                  'force': {'fighters': 14, 'bombers': 6},
                  'batteries': (s['id'] as int) % 6,
                },
        ),
      );
      await openApp(tester, store, size: size);
      await tester.tap(find.byIcon(Icons.play_arrow));
      await tester.pumpAndSettle();
      final view = mapOf(tester).view;
      final own = view.ownStars.first;
      await tapStar(tester, own.id);
      await picture(tester, '$name-bomber');
      await tapStar(
        tester,
        view.stars.values
            .firstWhere((s) => s.owner != 0 && own.travelTo(s) < 4)
            .id,
      );
      await picture(tester, '$name-bomber-schicken');
    });

    testWidgets('$name, many fleets', (tester) async {
      final store = newStore();
      await store.save(busySession(8));
      await openApp(tester, store, size: size);
      await tester.tap(find.byIcon(Icons.play_arrow));
      await tester.pumpAndSettle();
      await picture(tester, '$name-flotten');
    });

    testWidgets('$name, places', (tester) async {
      final store = newStore();
      await store.save(newSession(humans: 2));
      await openApp(tester, store, size: size);
      await tester.tap(find.byIcon(Icons.play_arrow));
      await tester.pumpAndSettle();
      await picture(tester, '$name-weitergeben');
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Neues Spiel'));
      await tester.pumpAndSettle();
      await picture(tester, '$name-neues-spiel');
      await tester.tap(find.text('Basis'));
      await tester.pumpAndSettle();
      await picture(tester, '$name-neues-spiel-basis');
      await tester.scrollUntilVisible(
        find.text('Spiel starten'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Spiel starten'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Spiel starten'));
      await tester.pumpAndSettle();
      await tapStar(tester, localSession(tester).view.ownStars.first.id);
      await picture(tester, '$name-basis');
    });

    testWidgets('$name, training', (tester) async {
      final store = newStore();
      await openApp(tester, store, size: size);
      await picture(tester, '$name-neu-hier');
      await tester.tap(find.text('Missionen'));
      await tester.pumpAndSettle();
      await picture(tester, '$name-uebungen');
      await tester.tap(find.text('Erste Flotte'));
      await tester.pumpAndSettle();
      await picture(tester, '$name-uebung-auftrag');
      await tester.ensureVisible(find.text('Beginnen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Beginnen'));
      await tester.pumpAndSettle();
      await picture(tester, '$name-uebung');
      await tapStar(tester, 0);
      await tapStar(tester, 1);
      await picture(tester, '$name-uebung-ziel');
      final session = localSession(tester);
      session.give(const SendFleet(0, 2, Force(fighters: 20)));
      await session.endRound();
      for (var i = 0; i < 4; i++) {
        await session.endRound();
      }
      session.give(SendFleet(0, 1, session.view.stars[0]!.force!));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Runde beenden'));
      await tester.pumpAndSettle();
      await picture(tester, '$name-uebung-ende');
      await tester.ensureVisible(find.text('Zu den Übungen').last);
      await tester.tap(find.text('Zu den Übungen').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.byType(AwardStrip), 100);
      await tester.pumpAndSettle();
      await picture(tester, '$name-erfolge-start');
      await tester.tap(find.byType(AwardStrip));
      await tester.pumpAndSettle();
      await picture(tester, '$name-erfolge');
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      for (var i = 0; i < 9; i++) {
        final outcome = Outcome(
          at: DateTime(2027),
          rules: RuleSet.values[i % 2],
          size: GalaxySize.medium,
          won: i % 3 > 0,
          rounds: 30 + i,
          rivals: [Rival.values[i % 6], Rival.values[(i + 1) % 4]],
          deeds: Deeds(taken: 12 + i, attacksWon: 9, destroyed: 140),
        );
        await store.storage.write('career.$i', jsonEncode(outcome.toJson()));
      }
      await tester.pumpWidget(const SizedBox());
      await openApp(tester, store, size: size);
      await tester.scrollUntilVisible(find.text('Bilanz'), 100);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bilanz'));
      await tester.pumpAndSettle();
      await picture(tester, '$name-bilanz');
      await tester.pumpWidget(const SizedBox());
      await openApp(tester, store, size: size);
      await tester.tap(find.text('Missionen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Übungen'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Zu zweit stärker'),
        100,
        scrollable: find.byType(Scrollable).last,
      );
      await picture(tester, '$name-uebungen-standard');
      await tester.scrollUntilVisible(
        find.text('Im Nebel'),
        -100,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.ensureVisible(find.text('Im Nebel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Im Nebel'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Beginnen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Beginnen'));
      await tester.pumpAndSettle();
      await picture(tester, '$name-uebung-nebel');
      for (final e in Exercise.values.skip(5)) {
        await tester.pumpWidget(const SizedBox());
        await openApp(tester, store, size: size);
        Navigator.push(
          tester.element(find.byType(AwardStrip, skipOffstage: false)),
          MaterialPageRoute<void>(
            builder: (_) => GameScreen(session: e.start(), store: store),
          ),
        ).ignore();
        await tester.pumpAndSettle();
        await picture(tester, '$name-${e.name}');
      }
    });

    testWidgets('$name, campaign', (tester) async {
      final store = newStore();
      await openApp(tester, store, size: size);
      await tester.tap(find.text('Missionen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kampagnen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Die stillen Sterne'));
      await tester.pumpAndSettle();
      await picture(tester, '$name-kampagne');
      await tester.pumpWidget(const SizedBox());
      for (final m in Mission.values.take(4)) {
        for (final key in [
          Hardness.normal.name,
          if (m.index.isEven) '0',
          '1',
        ]) {
          await store.storage.write('mission.${m.name}.$key', '{"at":0}');
        }
      }
      await openApp(tester, store, size: size);
      await tester.tap(find.text('Missionen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kampagnen'));
      await tester.pumpAndSettle();
      await picture(tester, '$name-kampagnen');
      await tester.tap(find.text('Die stillen Sterne'));
      await tester.pumpAndSettle();
      await picture(tester, '$name-kampagne-halb');
      for (final (title, part) in [
        ('Leere Speicher', 'mitte'),
        ('Nachtfall', 'unten'),
      ]) {
        await tester.scrollUntilVisible(find.text(title), 100);
        await tester.pumpAndSettle();
        await picture(tester, '$name-kampagne-$part');
      }
      await tester.scrollUntilVisible(find.text('Die weiße Lampe'), -100);
      await tester.ensureVisible(find.text('Die weiße Lampe'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Die weiße Lampe'));
      await tester.pumpAndSettle();
      await picture(tester, '$name-mission-auftrag');
      for (final m in Mission.values) {
        await tester.pumpWidget(const SizedBox());
        await openApp(tester, store, size: size);
        Navigator.push(
          tester.element(find.byType(AwardStrip, skipOffstage: false)),
          MaterialPageRoute<void>(
            builder: (_) =>
                GameScreen(session: m.start(Hardness.normal), store: store),
          ),
        ).ignore();
        await tester.pumpAndSettle();
        await picture(tester, '$name-mission-${m.name}');
      }
      final session = localSession(tester);
      final json = session.toJson();
      final state = json['state'] as Map<String, dynamic>;
      state['alive'] = [true, false, true];
      await tester.pumpWidget(const SizedBox());
      await openApp(tester, store, size: size);
      Navigator.push(
        tester.element(find.byType(AwardStrip, skipOffstage: false)),
        MaterialPageRoute<void>(
          builder: (_) =>
              GameScreen(session: LocalSession.fromJson(json), store: store),
        ),
      ).ignore();
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.emoji_events_outlined));
      await tester.pumpAndSettle();
      await picture(tester, '$name-mission-ende');
    });

    testWidgets('$name, pacts', (tester) async {
      final store = newStore();
      final all = newSession(players: 4, humans: 2)
        ..takeOverDevice()
        ..give(const OfferPact(1, vision: true));
      await all.endRound();
      all.takeOverDevice();
      await all.endRound();
      all.takeOverDevice();
      await all.endRound();
      await store.save(all);
      await openApp(tester, store, size: size);
      await tester.tap(find.byIcon(Icons.play_arrow));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      await picture(tester, '$name-angebot');
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.handshake_outlined));
      await tester.pumpAndSettle();
      await picture(tester, '$name-buendnis');
    });

    testWidgets('$name, transfers', (tester) async {
      final store = newStore();
      final own = busySession(8).view.ownStars.toList();
      await store.save(
        changed(
          busySession(8),
          (s) => s['owner'] == 0 && s['id'] != own.first.id
              ? {
                  'transfer': {'to': own.first.id, 'keep': 5},
                  'force': {'fighters': 14, 'bombers': 0},
                }
              : null,
        ),
      );
      await openApp(tester, store, size: size);
      await tester.tap(find.byIcon(Icons.play_arrow));
      await tester.pumpAndSettle();
      await tapStar(tester, own[1].id);
      await picture(tester, '$name-dauerauftrag');
      await tapStar(tester, own.first.id);
      await picture(tester, '$name-dauerauftrag-anlegen');
    });

    testWidgets('$name, online', (tester) async {
      final server = FakeServer()..remaining = 7300;
      final store = newStore();
      final online = OnlineStore(store);
      await online.remember(testServer, 'Anna');
      await online.add(
        OnlineTicket(testServer, 'ticket', names: const ['Anna', 'Ben']),
      );
      server.games.add(
        const OpenGame(
          id: 'x',
          seats: [SeatKind.human, SeatKind.forAll, SeatKind.computer],
          config: FakeServer.config,
          limitSeconds: 86400,
        ),
      );
      await openApp(tester, store, size: size);
      await picture(tester, '$name-online-start');
      await tester.tap(find.text('Online spielen'));
      await tester.pumpAndSettle();
      await picture(tester, '$name-online-wege');
      await tester.tap(find.text('Online-Spiel erstellen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('3'));
      await tester.pumpAndSettle();
      await picture(tester, '$name-online-erstellen');
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Offene Spiele'));
      await tester.pumpAndSettle();
      await picture(tester, '$name-online-offen');
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
      }
      await tester.scrollUntilVisible(find.text('Anna, Ben'), 100);
      await tester.tap(find.text('Anna, Ben'));
      await tester.pumpAndSettle();
      await picture(tester, '$name-online-warten');
      server.start();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Runde beenden'));
      await tester.pumpAndSettle();
      await picture(tester, '$name-online-fertig');
      await tester.tap(find.text('Warten auf Ben'));
      await tester.pumpAndSettle();
      await picture(tester, '$name-online-spieler');
    });
  }
}
