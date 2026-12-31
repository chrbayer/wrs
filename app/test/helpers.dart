import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wrs_app/main.dart';
import 'package:wrs_app/map/map_view.dart';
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

LocalSession newSession({
  int seed = 5,
  int players = 3,
  Victory victory = Victory.dominance75,
}) => LocalSession(
  id: 'test',
  state: newGame(GameConfig(seed: seed, players: players, victory: victory)),
);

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
