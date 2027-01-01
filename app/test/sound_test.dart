import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:turn_frame_app/turn_frame_app.dart' show CurveChart, StatsPage;
import 'package:wrs_app/map/camera.dart';
import 'package:wrs_app/screens/result_screen.dart';
import 'package:wrs_app/session/game_session.dart';
import 'package:wrs_app/session/save_store.dart';
import 'package:wrs_app/settings.dart';
import 'package:wrs_app/sound/sounds.dart';
import 'package:wrs_app/sound/soundscape.dart';
import 'package:wrs_core/wrs_core.dart';

import 'helpers.dart';

void main() {
  test('there is a file for everything that can be heard', () {
    String names(String folder) =>
        (Directory('assets/$folder')
                .listSync()
                .map((f) => f.path.split('/').last.split('.').first)
                .toList()
              ..sort())
            .join(' ');
    String sorted(Iterable<String> all) => (all.toList()..sort()).join(' ');
    expect(names('sounds'), sorted(Sound.values.map((s) => s.name)));
    final tracks = sorted(Tracks.all.map((t) => t.name));
    expect(names('music/ogg'), tracks);
    expect(names('music/mp3'), tracks);
  });

  group('the map sounds like', () {
    final start = viewFor(
      startOn(const GameConfig(seed: 1, players: 2, uprisings: false), const [
        StartStar('Home', 200, 250, rate: 3, ships: 30, owner: 0, home: true),
        StartStar('Free', 400, 250, rate: 3, ships: 9),
        StartStar('Far', 1300, 250, rate: 3, ships: 30, owner: 1, home: true),
      ]),
      0,
    );
    MapCamera over(num x, num y, {double zoom = 9}) => MapCamera()
      ..resize(const Size(1000, 700))
      ..zoom(zoom, Offset.zero)
      ..moveTo(Offset(x.toDouble(), y.toDouble()));

    test('what the star in the middle works on', () {
      for (final (work, track) in [
        (Production.fighters, Tracks.yard),
        (Production.bombers, Tracks.heavy),
        (Production.upgrade, Tracks.growth),
        (Production.battery, Tracks.weapons),
      ]) {
        final shares = soundscape(
          start.after(SetProduction(0, work)),
          over(200, 250),
        );
        expect(shares[track], greaterThan(0.7), reason: work.name);
        expect(shares.values.reduce((a, b) => a + b), closeTo(1, 1e-9));
      }
      expect(soundscape(start, over(400, 250))[Tracks.wind], greaterThan(0.7));
    });

    test('space from far away, and the unknown where nobody sees', () {
      final far = soundscape(start, over(200, 250, zoom: 0.01));
      expect(far.keys, {Tracks.space});
      expect(soundscape(start, over(900, 250)).keys, {Tracks.unknown});
      // A selected star of the player can be heard from everywhere.
      expect(soundscape(start, over(900, 250), selected: 0)[Tracks.yard], 0.4);
      expect(soundscape(start, over(900, 250), selected: 1).keys, {
        Tracks.unknown,
      });
    });
  });

  testWidgets('orders can be heard', (tester) async {
    final store = SaveStore(MemoryStorage());
    final heard = <String>[];
    store.sounds.effects.output = (name, _) => heard.add(name);
    await store.save(
      changed(
        newSession(),
        (s) => s['owner'] == 0
            ? {
                'force': {'fighters': 30, 'bombers': 8},
              }
            : null,
      ),
    );
    await openApp(tester, store);
    await tester.tap(find.byIcon(Icons.play_arrow));
    await tester.pumpAndSettle();
    final session = localSession(tester);
    final own = session.view.ownStars.first;
    final other = session.view.stars.values.firstWhere((s) => s.id != own.id);
    await tapStar(tester, own.id);
    expect(heard, ['select']);
    heard.clear();
    final both = SendFleet(
      own.id,
      other.id,
      const Force(fighters: 9, bombers: 3),
    );
    session.give(both);
    expect(heard, ['fighters', 'bombers']);
    heard.clear();
    session.takeBack(both);
    session.give(SetProduction(own.id, Production.bombers));
    expect(heard, ['undo', 'order']);
    heard.clear();
    await tester.tap(find.text('Runde beenden'));
    await tester.pumpAndSettle();
    expect(heard.first, 'round');
    store.settings.toggle(Toggles.sound);
    heard.clear();
    session.give(SetProduction(own.id, Production.battery));
    expect(heard, isEmpty);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('a lost game has numbers, and can be played again', (
    tester,
  ) async {
    for (final size in const [
      Size(360, 640),
      Size(800, 360),
      Size(1280, 720),
    ]) {
      final store = SaveStore(MemoryStorage());
      final heard = <String>[];
      final session = newSession(players: 2);
      // Without a ship against a strong neighbour.
      final json = session.toJson();
      final state = json['state'] as Map<String, dynamic>;
      state['stars'] = [
        for (final s in (state['stars'] as List).cast<Map<String, dynamic>>())
          {...s, 'owner': s['owner'] == 0 ? 0 : 1},
      ];
      await store.save(LocalSession.fromJson(json));
      await openApp(tester, store, size: size);
      store.sounds.effects.output = (name, _) => heard.add(name);
      await tester.tap(find.byIcon(Icons.play_arrow));
      await tester.pumpAndSettle();
      final first = localSession(tester);
      for (
        var i = 0;
        i < 6 && find.byType(ResultScreen).evaluate().isEmpty;
        i++
      ) {
        await tester.tap(find.text('Runde beenden'));
        await tester.pumpAndSettle();
        if (find.byTooltip('Schließen').evaluate().isNotEmpty) {
          await tester.tap(find.byTooltip('Schließen'));
          await tester.pumpAndSettle();
        }
      }
      expect(find.text('Niederlage'), findsOneWidget);
      expect(heard, contains('defeat'));
      await tester.ensureVisible(find.text('Karte ansehen'));
      await tester.tap(find.text('Karte ansehen'));
      await tester.pumpAndSettle();
      heard.clear();
      await tester.tap(find.byTooltip('Ergebnis'));
      await tester.pumpAndSettle();
      expect(heard, isEmpty);
      await tester.ensureVisible(find.text('Statistik'));
      await tester.tap(find.text('Statistik'));
      await tester.pumpAndSettle();
      expect(find.byType(StatsPage), findsOneWidget);
      expect(find.byType(CurveChart), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Noch einmal'));
      await tester.tap(find.text('Noch einmal'));
      await tester.pumpAndSettle();
      final again = localSession(tester);
      expect(again.id, isNot(first.id));
      expect(again.view.round, 1);
      expect(again.seats, first.seats);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpWidget(const SizedBox());
    }
  });
}
