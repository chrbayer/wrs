import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:turn_frame_app/turn_frame_app.dart';
import 'package:wrs_app/map/map_view.dart';
import 'package:wrs_app/online/online_store.dart';
import 'package:wrs_app/screens/game_screen.dart';
import 'package:wrs_app/screens/home_screen.dart';
import 'package:wrs_app/session/backup.dart';
import 'package:wrs_app/session/campaign.dart';
import 'package:wrs_app/session/career.dart';
import 'package:wrs_app/session/game_session.dart';
import 'package:wrs_app/session/save_store.dart';
import 'package:wrs_app/session/training.dart';
import 'package:wrs_core/wrs_core.dart';

import 'helpers.dart';
import 'mission_player.dart';

/// Every one of Korvath's stars now belongs to the first player.
LocalSession nearlyWon(Mission mission, [Hardness hardness = Hardness.normal]) {
  final json = mission.start(hardness).toJson();
  final state = json['state'] as Map<String, dynamic>;
  state['stars'] = [
    for (final s in (state['stars'] as List).cast<Map<String, dynamic>>())
      {...s, 'owner': s['owner'] == 1 ? 0 : s['owner']},
  ];
  return LocalSession.fromJson(json);
}

void main() {
  for (final mission in Mission.values) {
    test('${mission.name} can be done, but not by waiting', () {
      const seeds = 24;
      for (final hardness in Hardness.values) {
        var best = 0;
        for (final way in Way.values) {
          // It is easy to hold out at the lowest level.
          if (way == Way.waiting && hardness == Hardness.easy) continue;
          if (way == Way.joining && !mission.pacts) continue;
          var won = 0;
          for (var seed = 1; seed <= seeds; seed++) {
            if (playMission(mission, hardness, seed, way).isWon) won++;
          }
          if (way == Way.waiting) {
            expect(won, 0, reason: '$hardness');
          } else if (won > best) {
            best = won;
          }
        }
        expect(
          best,
          greaterThanOrEqualTo(switch (hardness) {
            Hardness.easy => seeds * 3 ~/ 4,
            Hardness.normal => seeds ~/ 3,
            Hardness.hard => 2,
          }),
          reason: '$hardness',
        );
      }
    });
  }

  test('levels change opponents and time', () {
    expect(
      [for (final h in Hardness.values) Mission.silence.limitOn(h)],
      [36, 28, 22],
    );
    expect(
      [
        for (final h in Hardness.values)
          (Mission.brigg.goalOn(h) as Hold).rounds,
      ],
      [14, 20, 24],
    );
    final ships = [
      for (final h in Hardness.values)
        Mission.skarn.begin(1, h).stars.last.force.fighters,
    ];
    expect(ships[0], lessThan(ships[1]));
    expect(ships[1], lessThan(ships[2]));
  });

  test('time runs out, and a lost star ends a mission', () {
    Map<String, dynamic> json(Mission m) => m.start(Hardness.normal).toJson();
    final late = json(Mission.silence);
    (late['state'] as Map<String, dynamic>)['round'] = 28;
    expect(LocalSession.fromJson(late).isOver, isFalse);
    (late['state'] as Map<String, dynamic>)['round'] = 29;
    expect(LocalSession.fromJson(late).isOver, isTrue);
    expect(LocalSession.fromJson(late).isWon, isFalse);

    final fallen = json(Mission.brigg);
    final star =
        ((fallen['state'] as Map<String, dynamic>)['stars'] as List).first
            as Map<String, dynamic>;
    star['owner'] = 1;
    expect(LocalSession.fromJson(fallen).isOver, isTrue);
    expect(LocalSession.fromJson(fallen).isWon, isFalse);
  });

  test('the first mission does not say what has happened', () {
    var view = Mission.silence.start(Hardness.normal).view;
    expect([view.stars[3]!.owner, view.stars[4]!.owner], [null, null]);
    view = Mission.oriel.start(Hardness.normal).view;
    // The one to make a pact with can be seen on the map.
    expect(view.stars[2]!.owner, 2);
  });

  test('the last mission begins with a partner who shares the view', () {
    final session = Mission.nightfall.start(Hardness.normal);
    expect(session.view.partner, 2);
    final again = LocalSession.fromJson(session.toJson());
    expect(again.view.partner, 2);
    expect(again.mission!.mission, Mission.nightfall);
  });

  test('extra goals are collected one by one and kept in a backup', () async {
    final store = SaveStore(MemoryStorage());
    final session = nearlyWon(Mission.silence, Hardness.hard);
    expect(session.isWon, isTrue);
    await store.career.note(session);
    var result = (await store.career.missions())[Mission.silence]!;
    expect(result.hardness, Hardness.hard);
    expect(result.bonuses, {0, 1});

    // Worse at an easier level: nothing gets lost.
    final json = nearlyWon(Mission.silence, Hardness.easy).toJson();
    (json['state'] as Map<String, dynamic>)['round'] = 20;
    await store.career.note(LocalSession.fromJson(json));
    result = (await store.career.missions())[Mission.silence]!;
    expect(result.hardness, Hardness.hard);
    expect(result.bonuses, {0, 1});

    final medals = await store.career.medals();
    expect(medals[Medal.campaign], 1);
    expect(medals[Medal.campaignExtras], 2);
    // Missions are not in the statistics.
    expect(medals[Medal.firstWin], 0);

    final text = await backupOf(OnlineStore(store)).write();
    final other = SaveStore(MemoryStorage());
    await backupOf(OnlineStore(other)).read(text);
    expect(await other.career.medals(), medals);
  });

  test('the awards ask for everything there is', () {
    expect(Medal.campaign.goal, Mission.values.length);
    expect(
      Medal.campaignExtras.goal,
      Mission.values.fold(0, (sum, m) => sum + m.bonuses.length),
    );
  });

  testWidgets('exercises come first until all are done or a mission is won', (
    tester,
  ) async {
    var store = SaveStore(MemoryStorage());
    await openApp(tester, store);
    expect(find.textContaining('Neu hier?'), findsOneWidget);
    await tester.tap(find.text('Missionen'));
    await tester.pumpAndSettle();
    expect(find.text('Erste Flotte'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());

    // All but one are done.
    Future<void> finish(SaveStore store, Exercise e) =>
        store.storage.write('training.${e.name}', '{"at":0}');
    for (final e in Exercise.values.skip(1)) {
      await finish(store, e);
    }
    await openApp(tester, store);
    expect(find.textContaining('Neu hier?'), findsNothing);
    await tester.tap(find.text('Missionen'));
    await tester.pumpAndSettle();
    expect(find.text('Erste Flotte'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await finish(store, Exercise.values.first);
    await openApp(tester, store);
    await tester.tap(find.text('Missionen'));
    await tester.pumpAndSettle();
    expect(find.text('0 von 7 geschafft'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());

    store = SaveStore(MemoryStorage());
    await store.career.note(nearlyWon(Mission.silence));
    await openApp(tester, store);
    expect(find.textContaining('Neu hier?'), findsNothing);
    await tester.tap(find.text('Missionen'));
    await tester.pumpAndSettle();
    expect(find.text('Die stillen Sterne'), findsOneWidget);
    expect(find.text('1 von 7 geschafft'), findsOneWidget);
  });

  testWidgets('a mission opens the next one', (tester) async {
    final store = SaveStore(MemoryStorage());
    await openApp(tester, store);
    await tester.tap(find.text('Missionen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kampagnen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Die stillen Sterne'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Haltet Brigg'), 100);
    await tester.ensureVisible(find.text('Haltet Brigg'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Haltet Brigg'));
    await tester.pumpAndSettle();
    // Still locked.
    expect(find.byType(MissionSheet), findsNothing);
    await tester.pumpWidget(const SizedBox());

    await store.save(nearlyWonSoon());
    await openApp(tester, store);
    // Not in the list of games.
    expect(find.text('Noch keine Spiele.'), findsOneWidget);
    await tester.tap(find.text('Missionen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kampagnen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Die stillen Sterne'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Kein Signal'), 100);
    await tester.ensureVisible(find.text('Kein Signal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kein Signal'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Weiterspielen · Runde 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Weiterspielen · Runde 1'));
    await tester.pumpAndSettle();
    expect(find.text('noch 28 Runden'), findsOneWidget);
    await tester.tap(find.byType(PopupMenuButton<void>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Auftrag'));
    await tester.pumpAndSettle();
    expect(find.text('Hol Tarn und Esk zurück.'), findsOneWidget);
    await tester.tap(find.text('Schließen'));
    await tester.pumpAndSettle();
    final session = localSession(tester);
    session.give(SendFleet(3, 4, session.view.stars[3]!.force!));
    await tester.pumpAndSettle();
    for (var i = 0; i < 4 && !session.isOver; i++) {
      await tester.tap(find.text('Runde beenden'));
      await tester.pumpAndSettle();
      // Reports of battles cover the map.
      if (!session.isOver &&
          find.text('Runde beenden').hitTestable().evaluate().isEmpty) {
        await tester.tapAt(const Offset(200, 20));
        await tester.pumpAndSettle();
      }
    }
    expect(session.isWon, isTrue);
    expect(find.text('Mission erfüllt'), findsOneWidget);
    await tester.ensureVisible(find.text('Nächste Mission'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nächste Mission'));
    await tester.pumpAndSettle();
    expect(find.text('Mission 2: Haltet Brigg'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Beginnen'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Beginnen'));
    await tester.pumpAndSettle();
    expect(localSession(tester).mission!.mission, Mission.brigg);
    expect(find.text('Ziel: Brigg halten'), findsOneWidget);
  });

  testWidgets('missions fit on every screen', (tester) async {
    for (final size in const [
      Size(360, 640),
      Size(800, 360),
      Size(1280, 720),
    ]) {
      for (final language in ['de', 'en']) {
        final store = SaveStore(MemoryStorage());
        await openApp(tester, store, size: size, language: language);
        for (final mission in Mission.values) {
          for (final session in [
            mission.start(Hardness.normal),
            // Its result with the end of the story.
            nearlyWon(mission),
          ]) {
            final context = tester.element(find.byType(HomeScreen));
            Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => GameScreen(session: session, store: store),
              ),
            ).ignore();
            await tester.pumpAndSettle();
            if (!session.isOver) {
              final map = tester.getRect(find.byType(MapView));
              expect(map.height, greaterThan(150), reason: '$size');
              final places = [
                for (final id in mapOf(tester).view.stars.keys)
                  placeOf(tester, id),
              ];
              for (final (i, place) in places.indexed) {
                expect(map.contains(place), isTrue);
                for (final other in places.skip(i + 1)) {
                  expect(
                    (place - other).distance,
                    greaterThan(size.width < 400 ? 22 : 30),
                    reason: '${mission.name} $size',
                  );
                }
              }
            }
            if (session.isOver) {
              await tester.tap(find.byIcon(Icons.emoji_events_outlined));
              await tester.pumpAndSettle();
              expect(find.byType(MissionTasks), findsOneWidget);
            }
            Navigator.of(context).popUntil((route) => route.isFirst);
            await tester.pumpAndSettle();
          }
        }
        await tester.pumpWidget(const SizedBox());
      }
    }
  });
}

/// The first mission with one star left to take and plenty to do it.
LocalSession nearlyWonSoon() {
  final json = Mission.silence.start(Hardness.normal).toJson();
  final state = json['state'] as Map<String, dynamic>;
  final stars = (state['stars'] as List).cast<Map<String, dynamic>>();
  stars[3]['owner'] = 0;
  final home = LocalSession.fromJson(json);
  home.give(SendFleet(0, 3, home.view.stars[0]!.force!));
  return home;
}
