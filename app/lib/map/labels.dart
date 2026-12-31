import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// What is more important gets its place first.
enum LabelKind { ships, chosenName, fleet, blip, name }

/// A text on the map in its final place.
class MapLabel {
  MapLabel({
    required this.kind,
    required this.area,
    required this.text,
    this.rounds,
    this.clock = false,
    this.color,
    this.anchor,
    this.crossed = false,
    this.crowded = false,
  });

  static const clockSize = 10.0;

  final LabelKind kind;
  final Rect area;
  final TextPainter text;

  /// Only for fleets: the second half, behind the [clock] if there is one.
  final TextPainter? rounds;
  final bool clock;

  /// Of the border, only for fleets.
  final Color? color;

  /// The place on the way that a label beside it belongs to.
  final Offset? anchor;

  /// Whether a line runs behind it.
  final bool crossed;

  /// Whether there was no free place left.
  final bool crowded;

  void paint(Canvas canvas, Color ground) {
    final color = this.color;
    if (anchor case final anchor? when color != null) {
      canvas.drawLine(anchor, area.center, Paint()..color = color);
    }
    final shape = RRect.fromRectAndRadius(
      area,
      Radius.circular(color == null ? 4 : area.height / 2),
    );
    if (color != null || crossed) {
      canvas.drawRRect(
        shape,
        Paint()..color = ground.withValues(alpha: color == null ? 0.7 : 0.9),
      );
    }
    if (color == null) {
      text.paint(canvas, area.center - text.size.center(Offset.zero));
      return;
    }
    canvas.drawRRect(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = color,
    );
    var x = area.left + _side;
    text.paint(canvas, Offset(x, area.center.dy - text.height / 2));
    x += text.width;
    if (clock) {
      _paintClock(canvas, Offset(x + clockSize / 2, area.center.dy));
      x += clockSize + _afterClock;
    }
    rounds?.paint(canvas, Offset(x, area.center.dy - rounds!.height / 2));
  }

  static void _paintClock(Canvas canvas, Offset at) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round
      ..color = Colors.white;
    canvas
      ..drawCircle(at, clockSize / 2 - 0.6, paint)
      ..drawLine(at, at - const Offset(0, 2.8), paint)
      ..drawLine(at, at + const Offset(2, 1), paint);
  }

  static const _side = 7.0, _afterClock = 2.5;

  static Size fleetSize(
    TextPainter ships,
    TextPainter rounds, {
    required bool clock,
  }) => Size(
    ships.width +
        rounds.width +
        2 * _side +
        (clock ? clockSize + _afterClock : 0),
    18,
  );

  void dispose() {
    text.dispose();
    rounds?.dispose();
  }
}

/// Finds places for labels so that none covers another one or a star.
class LabelPlacer {
  LabelPlacer({required this.stars, required this.lines});

  /// The room the stars and other things to see take.
  final List<Rect> stars;
  final List<(Offset, Offset)> lines;

  final labels = <MapLabel>[];

  bool _isFree(Rect area) {
    final room = area.inflate(1);
    return !stars.any(room.overlaps) &&
        !labels.any((l) => room.overlaps(l.area));
  }

  bool _isCrossed(Rect area) => lines.any((l) => _crosses(l.$1, l.$2, area));

  /// The number of ships, best above the star. It is never left out.
  void addShips(TextPainter text, Offset star, double reach) {
    final places = _around(text.size, star, reach);
    final free = places.where(_isFree).firstOrNull;
    _add(LabelKind.ships, text, free ?? places.first, crowded: free == null);
  }

  /// The size of a fleet on the radar. Without room it is left out.
  void addBlip(TextPainter text, Offset place, double reach) {
    final free = _around(text.size, place, reach).where(_isFree).firstOrNull;
    if (free == null) {
      text.dispose();
    } else {
      _add(LabelKind.blip, text, free);
    }
  }

  void _add(
    LabelKind kind,
    TextPainter text,
    Rect area, {
    bool crowded = false,
  }) => labels.add(
    MapLabel(
      kind: kind,
      area: area,
      text: text,
      crossed: _isCrossed(area),
      crowded: crowded,
    ),
  );

  /// The name of a star, best where no line runs. Without room it is left out,
  /// unless the star is chosen.
  void addName(
    TextPainter text,
    Offset star,
    double reach, {
    required bool chosen,
  }) {
    final [above, below, right, left] = _around(text.size, star, reach);
    final beyond = above.translate(0, -_shipsHeight);
    final free = [below, beyond, right, left].where(_isFree).toList();
    if (free.isEmpty && !chosen) {
      text.dispose();
      return;
    }
    final area =
        free.where((a) => !_isCrossed(a)).firstOrNull ??
        free.firstOrNull ??
        below;
    _add(
      chosen ? LabelKind.chosenName : LabelKind.name,
      text,
      area,
      crowded: free.isEmpty,
    );
  }

  /// A fleet on its way [from] here [to] its star: on the line as near as
  /// possible to [best], a part of the way, or else beside it. The clock is
  /// given up on short lines and before the label leaves the line. It is never left out.
  void addFleet(
    TextPainter ships,
    TextPainter rounds,
    Offset from,
    Offset to,
    double best,
    Color color,
  ) {
    final way = to - from;
    final side = way.distance < 1
        ? const Offset(0, 1)
        : Offset(-way.dy, way.dx) / way.distance;
    final parts = [for (var i = 1; i < 10; i++) i / 10]
      ..sort((a, b) => (a - best).abs().compareTo((b - best).abs()));

    MapLabel? crowded;
    var least = double.infinity;
    for (final beside in const [
      [0.0],
      [-20.0, 20.0],
      [-29.0, 29.0],
      [-38.0, 38.0],
      [-50.0, 50.0],
      [-64.0, 64.0],
    ]) {
      for (final clock in const [true, false]) {
        final size = MapLabel.fleetSize(ships, rounds, clock: clock);
        // Enough of a short line has to stay visible.
        if (clock && way.distance < size.width * 1.8) continue;
        for (final part in parts) {
          for (final offset in beside) {
            final on = Offset.lerp(from, to, part)!;
            final area = Rect.fromCenter(
              center: on + side * offset,
              width: size.width,
              height: size.height,
            );
            final free = _isFree(area);
            final hidden = free ? 0.0 : _overlap(area.inflate(1));
            if (!free && hidden >= least) continue;
            final label = MapLabel(
              kind: LabelKind.fleet,
              area: area,
              text: ships,
              rounds: rounds,
              clock: clock,
              color: color,
              anchor: offset == 0 ? null : on,
              crowded: !free,
            );
            if (free) {
              labels.add(label);
              return;
            }
            least = hidden;
            crowded = label;
          }
        }
      }
    }
    labels.add(crowded!);
  }

  double _overlap(Rect area) {
    var sum = 0.0;
    for (final other in stars.followedBy(labels.map((l) => l.area))) {
      if (!area.overlaps(other)) continue;
      final both = area.intersect(other);
      sum += both.width * both.height;
    }
    return sum;
  }

  /// With some room to spare, so that it is never a close call.
  static const _shipsHeight = 19.0;

  /// Above, below, right and left of a star.
  static List<Rect> _around(Size size, Offset star, double reach) {
    Rect at(double x, double y) => Rect.fromCenter(
      center: star + Offset(x, y),
      width: size.width + 4,
      height: size.height,
    );
    final high = reach + 3 + size.height / 2, wide = reach + 5 + size.width / 2;
    return [at(0, -high), at(0, high), at(wide, 0), at(-wide, 0)];
  }

  /// Whether the line from [a] to [b] touches [area].
  static bool _crosses(Offset a, Offset b, Rect area) {
    final d = b - a;
    var start = 0.0, end = 1.0;
    for (final (from, step, low, high) in [
      (a.dx, d.dx, area.left, area.right),
      (a.dy, d.dy, area.top, area.bottom),
    ]) {
      if (step.abs() < 1e-9) {
        if (from < low || from > high) return false;
        continue;
      }
      final one = (low - from) / step, two = (high - from) / step;
      start = math.max(start, math.min(one, two));
      end = math.min(end, math.max(one, two));
    }
    return start <= end;
  }
}
