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

Future<void> tapStar(WidgetTester tester, int id) async {
  final map = mapOf(tester);
  final star = map.view.stars[id]!;
  await tester.tapAt(
    tester.getTopLeft(find.byType(MapView)) +
        map.camera.toScreen(star.x, star.y),
  );
  // The map waits a moment in case the tap becomes something else.
  await tester.pumpAndSettle(const Duration(milliseconds: 400));
}
