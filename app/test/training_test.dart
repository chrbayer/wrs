import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:turn_frame_app/turn_frame_app.dart';
import 'package:wrs_ai/wrs_ai.dart';
import 'package:wrs_app/map/map_view.dart';
import 'package:wrs_app/online/online_store.dart';
import 'package:wrs_app/screens/game_screen.dart';
import 'package:wrs_app/screens/home_screen.dart';
import 'package:wrs_app/session/backup.dart';
import 'package:wrs_app/session/career.dart';
import 'package:wrs_app/session/game_session.dart';
import 'package:wrs_app/session/save_store.dart';
import 'package:wrs_app/session/training.dart';
import 'package:wrs_core/wrs_core.dart';

import 'helpers.dart';

/// Rounds until the goal is reached, or null if the player is beaten or too
/// slow.
int? play(Exercise exercise, int seed, List<Command> Function(PlayerView) me) {
  var state = exercise.begin(seed);
  while (state.round < 150) {
    final view = viewFor(state, 0);
    if (state.winner == 0 || exercise.goal.isReached(view)) return state.round;
    if (state.winner != null || !state.alive[0]) return null;
    state = resolveRound(state, [
      me(view),
      for (var p = 1; p < state.players; p++) _others(exercise, state, p),
    ]).state;
  }
  return null;
}

List<Command> _others(Exercise exercise, GameState state, int player) =>
    computerCommands(
      viewFor(state, player),
      exercise.others[player - 1].character!.tactic,
    );

/// Offers a pact and joins the attacks of the partner.
List<Command> _withPartner(PlayerView view) {
  final stars = view.stars;
  final home = stars[0]!;
  final joined = [
    for (final f in view.fleets)
      if (f.owner == 2 && ![0, 2].contains(stars[f.to]?.owner))
        for (final o in stars.values)
          if (o.owner == 0 &&
              o.force!.fighters > 9 &&
              view.round + o.travelTo(stars[f.to]!) == f.arrives)
            SendFleet(o.id, f.to, Force(fighters: o.force!.fighters - 6)),
  ];
  return [
    if (view.partner == null && view.offers.every((o) => o.from != 0))
      const OfferPact(2, vision: true),
    ...joined,
    if (joined.isEmpty && home.owner == 0 && home.force!.fighters > 25)
      SendFleet(0, 1, Force(fighters: home.force!.fighters - 15)),
  ];
}

void main() {
  for (final exercise in Exercise.values) {
    test('${exercise.name} can be done, but not by waiting', () {
      var safe = 0;
      for (var seed = 1; seed <= 40; seed++) {
        final won = play(
          exercise,
          seed,
          exercise == Exercise.partners ? _withPartner : computerCommands,
        );
        expect(won, isNotNull, reason: 'seed $seed');
        expect(play(exercise, seed, (_) => const []), isNull);
        // Whoever first has to read everything is not overrun.
        var state = exercise.begin(seed);
        for (var i = 0; i < 12; i++) {
          state = resolveRound(state, [
            const [],
            for (var p = 1; p < state.players; p++) _others(exercise, state, p),
          ]).state;
        }
        if (state.stars[0].owner == 0) safe++;
      }
      expect(safe, 40);
    });
  }

  testWidgets('the first exercise leads through and brings an award', (
    tester,
  ) async {
    final store = SaveStore(MemoryStorage());
    await openApp(tester, store);
    await tester.tap(find.text('Missionen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Erste Flotte'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Beginnen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Beginnen'));
    await tester.pumpAndSettle();
    void says(String text) => expect(
      find.descendant(
        of: find.byType(HintCard),
        matching: find.textContaining(text),
      ),
      findsOneWidget,
    );
    Future<void> endRound() async {
      await tester.tap(find.text('Runde beenden'));
      await tester.pumpAndSettle();
      // Reports of battles cover the map.
      if (find.text('Runde beenden').hitTestable().evaluate().isEmpty &&
          find.byType(AlertDialog).evaluate().isEmpty) {
        await tester.tapAt(const Offset(200, 20));
        await tester.pumpAndSettle();
      }
    }

    final session = localSession(tester);
    final before = placeOf(tester, 1);
    says('Der blaue Stern');
    await tapStar(tester, 0);
    says('Graue Sterne');
    await tapStar(tester, 1);
    says('wie lange der Flug');
    await tester.tap(find.textContaining('Schicken: '));
    await tester.pumpAndSettle();
    says('Der Befehl steht');
    expect(placeOf(tester, 1), before);
    await endRound();
    says('Der Stern gehört jetzt dir');
    expect(mapOf(tester).goals, {2});

    // It goes on after a break.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Begonnen: Runde 2'), findsOneWidget);
    await tester.tap(find.text('Erste Flotte'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Weiterspielen · Runde 2'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Weiterspielen · Runde 2'));
    await tester.pumpAndSettle();
    says('Der Stern gehört jetzt dir');
    await tester.tap(find.byTooltip('Verstanden'));
    await tester.pumpAndSettle();
    says('Erobere die beiden');
    final again = localSession(tester);
    expect(again, isNot(same(session)));
    await endRound();
    await endRound();
    again.give(SendFleet(1, 2, again.view.stars[1]!.force!));
    await tester.pumpAndSettle();
    await endRound();
    for (var i = 0; i < 3 && !again.isOver; i++) {
      await endRound();
    }
    expect(find.text('Übung geschafft'), findsOneWidget);
    await tester.ensureVisible(find.text('Nächste Übung'));
    await tester.tap(find.text('Nächste Übung'));
    await tester.pumpAndSettle();
    expect(localSession(tester).training!.exercise, Exercise.growth);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    // Exercises are not in the list of games.
    expect(find.text('Noch keine Spiele.'), findsOneWidget);
    expect((await store.career.medals())[Medal.basicTraining], 1);
  });

  testWidgets('exercises fit on every screen', (tester) async {
    for (final size in const [
      Size(360, 640),
      Size(800, 360),
      Size(1280, 720),
    ]) {
      for (final language in ['de', 'en']) {
        final store = SaveStore(MemoryStorage());
        await openApp(tester, store, size: size, language: language);
        for (final exercise in Exercise.values) {
          final context = tester.element(find.byType(HomeScreen));
          Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) =>
                  GameScreen(session: exercise.start(), store: store),
            ),
          ).ignore();
          await tester.pumpAndSettle();
          // All hints, one after another.
          for (var i = 0; i < 4; i++) {
            final read = find.descendant(
              of: find.byType(HintCard),
              matching: find.byType(IconButton),
            );
            if (read.evaluate().isEmpty) break;
            await tester.ensureVisible(read);
            await tester.tap(read);
            await tester.pumpAndSettle();
          }
          // The stars do not hide each other, and can be reached.
          final map = tester.getRect(find.byType(MapView));
          expect(map.height, greaterThan(150), reason: '$size');
          // Far enough from each other for a finger.
          final places = [
            for (final id in mapOf(tester).view.stars.keys) placeOf(tester, id),
          ];
          for (final (i, place) in places.indexed) {
            for (final other in places.skip(i + 1)) {
              expect(
                (place - other).distance,
                greaterThan(30),
                reason: '${exercise.name} $size',
              );
            }
          }
          for (final id in mapOf(tester).view.stars.keys) {
            expect(map.contains(placeOf(tester, id)), isTrue);
          }
          Navigator.pop(tester.element(find.byType(GameScreen)));
          await tester.pumpAndSettle();
        }
        await tester.pumpWidget(const SizedBox());
      }
    }
  });

  test('the pact exercise ends when nobody needs a pact any more', () {
    final session = Exercise.partners.start();
    expect(session.isOver, isFalse);
    final json = session.toJson();
    ((json['state'] as Map<String, dynamic>)['alive'] as List)[1] = false;
    final late = LocalSession.fromJson(json);
    expect(late.isOver, isTrue);
    expect(late.isWon, isFalse);
  });

  testWidgets('hints lead to a pact', (tester) async {
    final store = SaveStore(MemoryStorage());
    await openApp(tester, store);
    await tester.tap(find.text('Missionen'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Standard'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.scrollUntilVisible(
      find.text('Zu zweit stärker'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zu zweit stärker'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Beginnen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Beginnen'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Wähle oben den Händedruck'), findsOneWidget);
    final session = localSession(tester);
    session.give(const OfferPact(2, vision: true));
    await tester.pumpAndSettle();
    expect(find.textContaining('bis Grün antwortet'), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      await session.endRound();
    }
    await tester.pumpAndSettle();
    expect(session.view.partner, 2);
    expect(session.isOver, isFalse);
  });

  testWidgets('a finished game brings its awards once', (tester) async {
    final store = SaveStore(MemoryStorage());
    // Nearly won: the only other star falls at once.
    final json = newSession(players: 2).toJson();
    final state = json['state'] as Map<String, dynamic>;
    final home =
        ((state['stars'] as List).firstWhere((s) => (s as Map)['owner'] == 0)
                as Map)['id']
            as int;
    state['stars'] = [
      for (final s in (state['stars'] as List).cast<Map<String, dynamic>>())
        {...s, 'owner': s['id'] == home || s['owner'] == 1 ? s['owner'] : 0},
    ];
    await store.save(LocalSession.fromJson(json));
    await openApp(tester, store);
    await tester.tap(find.byIcon(Icons.play_arrow));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Runde beenden'));
    await tester.pumpAndSettle();
    expect(find.text('Sieg!'), findsOneWidget);
    expect(find.text('Neue Erfolge'), findsOneWidget);
    expect(find.text('Erster Sieg'), findsOneWidget);
    expect(find.text('Blitzsieg'), findsOneWidget);
    await tester.ensureVisible(find.text('Hauptmenü').last);
    await tester.tap(find.text('Hauptmenü').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byType(AwardStrip), 100);
    await tester.tap(find.byType(AwardStrip));
    await tester.pumpAndSettle();
    expect(find.text('3 von 18 erreicht'), findsOneWidget);
    await tester.tap(find.text('Bilanz'));
    await tester.pumpAndSettle();
    expect(find.text('1 Sieg, 0 Niederlagen'), findsOneWidget);
    // Once for the rules and once for the only opponent.
    expect(find.text('1 gewonnen, 0 verloren'), findsNWidgets(2));

    final session = (await store.load('test'))!;
    expect(await store.career.note(session), isEmpty);
    // They come back with a backup.
    final text = await backupOf(OnlineStore(store)).write();
    final other = SaveStore(MemoryStorage());
    await backupOf(OnlineStore(other)).read(text);
    expect(await other.career.medals(), await store.career.medals());
  });

  test('games of several people do not count', () async {
    final store = SaveStore(MemoryStorage());
    final json = newSession(humans: 2).toJson();
    (json['state'] as Map<String, dynamic>)['winner'] = 0;
    final session = LocalSession.fromJson(json);
    expect(session.isOver, isTrue);
    expect(await store.career.note(session), isEmpty);
  });

  test('medals count what they say', () {
    Outcome game({
      bool won = true,
      RuleSet rules = RuleSet.standard,
      List<Rival> rivals = const [Rival.rush],
      Deeds deeds = const Deeds(taken: 30, lost: 1),
      int rounds = 26,
    }) => Outcome(
      at: DateTime(2027),
      rules: rules,
      size: GalaxySize.medium,
      won: won,
      rounds: rounds,
      rivals: rivals,
      deeds: deeds,
    );
    Set<Medal> reached(List<Outcome> games) => {
      for (final m in Medal.values)
        if (m.progress(games, const {}, const {}) >= m.goal) m,
    };
    expect(reached([game(won: false)]), {Medal.firstStar});
    expect(reached([game()]), {Medal.firstStar, Medal.firstWin});
    expect(
      reached([
        game(rivals: [Rival.balanced, Rival.fortress, Rival.economy]),
        game(rules: RuleSet.basic),
        game(won: false, rivals: [Rival.human]),
        game(won: false),
      ]),
      {
        Medal.firstStar,
        Medal.firstWin,
        Medal.hundredStars,
        Medal.threeRivals,
        Medal.allRules,
        Medal.allCharacters,
      },
    );
    expect(
      reached([
        game(
          rounds: 25,
          rivals: [Rival.human],
          deeds: const Deeds(fortresses: 1, calmed: 1, together: 1),
        ),
      ]),
      {
        Medal.firstWin,
        Medal.quickWin,
        Medal.unbeaten,
        Medal.humanWin,
        Medal.fortress,
        Medal.calm,
        Medal.partners,
      },
    );
  });
}
