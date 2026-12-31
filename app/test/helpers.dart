import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wrs_ai/wrs_ai.dart';
import 'package:wrs_app/main.dart';
import 'package:wrs_app/map/map_view.dart';
import 'package:wrs_app/screens/game_screen.dart';
import 'package:wrs_app/session/advisor.dart';
import 'package:wrs_app/session/game_session.dart';
import 'package:wrs_app/session/save_store.dart';
import 'package:wrs_core/wrs_core.dart';

class MemoryStorage implements TextStorage {
  final values = <String, String>{};

  @override
  Future<Set<String>> keys() async => values.keys.toSet();
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> remove(String key) async => values.remove(key);
}

/// A language model whose answers come from the test.
class FakeAdvisor implements Advisor {
  ModelServer? server;
  final open = <Completer<String>>[];
  bool closed = false;

  @override
  Future<String> ask(AdvisedTurn turn) {
    final answer = Completer<String>();
    open.add(answer);
    return answer.future;
  }

  @override
  void close() => closed = true;
}

/// The real fonts, as those of the tests are much wider.
Future<void> loadFonts() async {
  final cache = File(Platform.resolvedExecutable).parent.parent.parent.path;
  for (final (family, file) in [
    ('Roboto', 'Roboto-Regular.ttf'),
    ('MaterialIcons', 'MaterialIcons-Regular.otf'),
  ]) {
    final bytes = File('$cache/material_fonts/$file').readAsBytesSync();
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
  }
}

LocalSession newSession({
  int seed = 5,
  int players = 3,
  Victory victory = Victory.dominance75,
  int humans = 1,
}) => LocalSession(
  id: 'test',
  seats: [
    for (var p = 0; p < players; p++) p < humans ? Seat.human : Seat.balanced,
  ],
  state: newGame(GameConfig(seed: seed, players: players, victory: victory)),
);

/// Makes changes to the stars that would take many rounds to play.
LocalSession changed(
  LocalSession session,
  Map<String, dynamic>? Function(Map<String, dynamic> star) change,
) {
  final all = jsonDecode(jsonEncode(session.toJson())) as Map<String, dynamic>;
  final state = all['state'] as Map<String, dynamic>;
  state['stars'] = [
    for (final s in state['stars'] as List)
      {...s as Map<String, dynamic>, ...?change(s)},
  ];
  return LocalSession.fromJson(all);
}

/// A game in which nearly every own star has just sent its ships somewhere.
LocalSession busySession(int seed) {
  final session = newSession(seed: seed);
  for (var i = 0; i < 16; i++) {
    computerCommands(session.view).forEach(session.give);
    unawaited(session.endRound());
  }
  for (final own in session.view.ownStars.toList()) {
    if (own.force!.isEmpty) continue;
    final others = [
      for (final o in session.view.stars.values)
        if (o.id != own.id) o,
    ]..sort((a, b) => own.distanceSquared(a).compareTo(own.distanceSquared(b)));
    session.give(SendFleet(own.id, others[own.id % 3].id, own.force!));
  }
  return session;
}

Future<void> openApp(
  WidgetTester tester,
  SaveStore store, {
  Size size = const Size(400, 800),
  String language = 'de',
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(WrsApp(store: store, locale: Locale(language)));
  await tester.pumpAndSettle();
}

LocalSession localSession(WidgetTester tester) =>
    tester.widget<GameScreen>(find.byType(GameScreen)).session as LocalSession;

MapView mapOf(WidgetTester tester) => tester.widget(find.byType(MapView));

/// Where a star is on the screen.
Offset placeOf(WidgetTester tester, int id) {
  final map = mapOf(tester);
  final star = map.view.stars[id]!;
  return tester.getTopLeft(find.byType(MapView)) +
      map.camera.toScreen(star.x, star.y);
}

/// Long enough that the next tap does not make it a double tap.
Future<void> settle(WidgetTester tester) =>
    tester.pumpAndSettle(const Duration(milliseconds: 400));

Future<void> tapStar(WidgetTester tester, int id, {int times = 1}) async {
  final at = placeOf(tester, id);
  for (var i = 0; i < times; i++) {
    await tester.tapAt(at);
    await tester.pump(const Duration(milliseconds: 80));
  }
  await settle(tester);
}

Future<void> clickAt(
  WidgetTester tester,
  Offset at, {
  bool right = false,
  int times = 1,
}) async {
  for (var i = 0; i < times; i++) {
    await tester.tapAt(
      at,
      kind: PointerDeviceKind.mouse,
      buttons: right ? kSecondaryButton : kPrimaryButton,
    );
    await tester.pump(const Duration(milliseconds: 80));
  }
  await settle(tester);
}
