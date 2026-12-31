import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:wrs_core/wrs_core.dart';

import '../theme.dart';
import 'camera.dart';

/// Radius of a star in map units.
double starRadius(int rate) => 10 + rate * 2.5;

class MapPainter extends CustomPainter {
  MapPainter({
    required this.view,
    required this.camera,
    required this.selected,
    required this.target,
    required this.battles,
  }) : super(repaint: camera);

  final PlayerView view;
  final MapCamera camera;
  final int? selected, target;

  /// Stars somebody fought over in the last round.
  final Set<int> battles;

  static final _dust = () {
    final random = math.Random(4);
    return [
      for (var i = 0; i < 260; i++)
        (
          x: -300 + random.nextDouble() * (Rules.mapWidth + 600),
          y: -300 + random.nextDouble() * (Rules.mapHeight + 600),
          light: 0.1 + random.nextDouble() * 0.35,
        ),
    ];
  }();

  Offset _at(StarView s) => camera.toScreen(s.x, s.y);
  double _radius(StarView s) => math.max(7, starRadius(s.rate) * camera.scale);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..drawColor(space, BlendMode.src);
    _paintSight(canvas);
    for (final d in _dust) {
      canvas.drawCircle(
        camera.toScreen(d.x, d.y),
        0.8,
        Paint()..color = Colors.white.withValues(alpha: d.light),
      );
    }
    for (final fleet in view.fleets) {
      _paintFleet(canvas, fleet);
    }
    if (view.stars[selected] case final from?) {
      if (view.stars[target] case final to?) {
        _arrow(canvas, _at(from), _at(to), Colors.white, 3);
      }
    }
    for (final star in view.stars.values) {
      _paintStar(canvas, star);
    }
  }

  void _paintSight(Canvas canvas) {
    if (!view.config.fog || view.winner != null) return;
    var area = Path();
    for (final s in view.ownStars) {
      final circle = Path()
        ..addOval(
          Rect.fromCircle(center: _at(s), radius: Rules.sight * camera.scale),
        );
      area = Path.combine(PathOperation.union, area, circle);
    }
    canvas
      ..drawPath(area, Paint()..color = const Color(0xFF111C33))
      ..drawPath(
        area,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0xFF2A3D63),
      );
  }

  void _paintStar(Canvas canvas, StarView star) {
    final at = _at(star), radius = _radius(star);
    var color = colorOf(star.owner);
    if (!star.inSight) color = Color.lerp(color, space, 0.55)!;
    if (star.inSight) {
      canvas.drawCircle(
        at,
        radius * 1.7,
        Paint()
          ..shader = RadialGradient(
            colors: [color.withValues(alpha: 0.35), color.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: at, radius: radius * 1.7)),
      );
    }
    canvas.drawCircle(
      at,
      radius,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.35),
          colors: [Color.lerp(color, Colors.white, 0.45)!, color],
        ).createShader(Rect.fromCircle(center: at, radius: radius)),
    );
    if (star.production == Production.upgrade) {
      canvas.drawArc(
        Rect.fromCircle(center: at, radius: radius + 4),
        -math.pi / 2,
        math.max(0.15, star.progress / star.rate) * 2 * math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = Colors.white,
      );
    }
    if (battles.contains(star.id)) {
      canvas.drawCircle(
        at,
        radius + 8,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0xFFFF9F43),
      );
    }
    if (star.id == selected || star.id == target) {
      canvas.drawCircle(
        at,
        radius + 5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = star.id == selected
              ? const Color(0xFF00E5FF)
              : Colors.white,
      );
    }
    final ink = star.inSight ? Colors.white : Colors.white54;
    final counted = star.counted;
    final exact = counted == null || star.owner == null;
    final ships = switch (star.force?.total) {
      null => '?',
      final n when exact => '$n',
      final n => '($n)',
    };
    _text(canvas, ships, at - Offset(0, radius + 11), ink, 14, bold: true);
    // Names would only overlap when the map is small.
    if (camera.scale > 0.45) {
      _text(canvas, star.name, at + Offset(0, radius + 11), ink, 11);
    }
  }

  void _paintFleet(Canvas canvas, Fleet fleet) {
    final from = view.stars[fleet.from], to = view.stars[fleet.to];
    if (from == null || to == null) return;
    final color = colorOf(fleet.owner);
    final a = _at(from), b = _at(to);
    final planned = fleet.departed == view.round;
    final way =
        (view.round - fleet.departed) / (fleet.arrives - fleet.departed);
    canvas.drawLine(
      a,
      b,
      Paint()
        ..strokeWidth = 1
        ..color = color.withValues(alpha: 0.35),
    );
    final here = Offset.lerp(a, b, planned ? 0 : way)!;
    _arrow(canvas, here, b, color, planned ? 2.5 : 2);
    final at = Offset.lerp(here, b, planned ? 0.5 : 0.25)!;
    final label = '${fleet.force.total} · ${fleet.arrives - view.round}';
    final box = Rect.fromCenter(
      center: at,
      width: 14 + label.length * 7,
      height: 18,
    );
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(9)),
        Paint()..color = space.withValues(alpha: 0.85),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(9)),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = color,
      );
    _text(canvas, label, at, Colors.white, 12);
  }

  void _arrow(
    Canvas canvas,
    Offset from,
    Offset to,
    Color color,
    double width,
  ) {
    final way = to - from;
    if (way.distance < 1) return;
    final direction = way / way.distance;
    final end = to - direction * math.min(way.distance * 0.3, 26);
    final side = Offset(-direction.dy, direction.dx) * 5;
    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(from, end, paint)
      ..drawPath(
        Path()..addPolygon([
          end + direction * 6,
          end - direction * 5 + side,
          end - direction * 5 - side,
        ], true),
        paint,
      );
  }

  void _text(
    Canvas canvas,
    String text,
    Offset center,
    Color color,
    double size, {
    bool bold = false,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontFamily: 'Roboto',
          fontWeight: bold ? FontWeight.bold : FontWeight.normal,
          shadows: const [Shadow(blurRadius: 3)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter
      ..paint(canvas, center - painter.size.center(Offset.zero))
      ..dispose();
  }

  @override
  bool shouldRepaint(MapPainter old) =>
      old.view != view || old.selected != selected || old.target != target;
}
