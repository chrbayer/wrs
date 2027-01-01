import 'dart:math' as math;
import 'dart:ui';

import 'package:turn_frame_app/turn_frame_app.dart' show Track;
import 'package:wrs_core/wrs_core.dart';

import '../map/camera.dart';
import 'sounds.dart';

/// What the map sounds like, as shares that add up to 1. Comes only from what
/// the player can see anyway, so it gives nothing away.
Map<Track, double> soundscape(
  PlayerView view,
  MapCamera camera, {
  int? selected,
}) {
  final screen = camera.size;
  if (screen.isEmpty) return const {};
  final middle = screen.center(Offset.zero);
  StarView? star;
  var closest = double.infinity;
  for (final s in view.stars.values) {
    final distance = (camera.toScreen(s.x, s.y) - middle).distance;
    if (distance < closest) (star, closest) = (s, distance);
  }
  // The closer to the middle and the larger, the louder is its work.
  final reach = screen.shortestSide * 0.4;
  final close = (1 - closest / reach).clamp(0.0, 1.0);
  // With the whole map on screen there is no star in particular.
  final small = math.max(0.6, camera.wholeScale);
  final large = ((camera.scale - small) / 0.5).clamp(0.0, 1.0);
  var share = 0.85 * close * large;
  // An own star that is selected can always be heard a little.
  final chosen = view.stars[selected];
  if (chosen != null && chosen.owner == view.player && share < 0.4) {
    star = chosen;
    share = 0.4;
  }
  final around = camera.middle;
  final known =
      !view.config.fog ||
      camera.scale < 1.2 * camera.wholeScale ||
      view.winner != null ||
      view.lookouts.any(
        (s) =>
            math.pow(s.x - around.dx, 2) + math.pow(s.y - around.dy, 2) <=
            Rules.sight * Rules.sight,
      );
  return {
    if (star != null && share > 0) _trackOf(star, view): share,
    known ? Tracks.space : Tracks.unknown: 1 - share,
  };
}

Track _trackOf(StarView star, PlayerView view) => switch (star.production) {
  _ when star.owner == null => Tracks.wind,
  _ when star.owner != view.player => Tracks.foreign,
  Production.bombers => Tracks.heavy,
  Production.upgrade => Tracks.growth,
  Production.battery => Tracks.weapons,
  Production.fighters || null => Tracks.yard,
};
