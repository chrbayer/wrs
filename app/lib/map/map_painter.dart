import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:wrs_core/wrs_core.dart';

import '../texts.dart';
import '../theme.dart';
import 'camera.dart';
import 'labels.dart';

/// Radius of a star in map units.
double starRadius(int rate) => 10 + rate * 2.5;

class MapPainter extends CustomPainter {
  MapPainter({
    required this.view,
    required this.camera,
    required this.selected,
    required this.target,
    required this.battles,
    required this.goals,
  }) : super(repaint: camera);

  final PlayerView view;
  final MapCamera camera;
  final int? selected, target;

  /// Stars somebody fought over in the last round.
  final Set<int> battles;

  /// Stars to take, with a broken ring.
  final Set<int> goals;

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
    for (final star in view.ownStars) {
      _paintTransfer(canvas, star);
    }
    for (final fleet in view.fleets) {
      _paintFleet(canvas, fleet);
    }
    for (final blip in view.blips) {
      _paintBlip(canvas, blip);
    }
    if (view.stars[selected] case final from?) {
      if (view.stars[target] case final to?) {
        _arrow(canvas, _at(from), _at(to), Colors.white, 3);
      }
    }
    for (final star in view.stars.values) {
      _paintStar(canvas, star);
    }
    // On top of everything, so that nothing runs through a text.
    canvas
      ..save()
      ..translate(camera.sheet.dx, camera.sheet.dy);
    for (final label in placeLabels()) {
      label
        ..paint(canvas, space)
        ..dispose();
    }
    canvas.restore();
  }

  /// How far a star reaches with the rings around it.
  double _reach(StarView s) =>
      _radius(s) +
      (battles.contains(s.id)
          ? 9
          : s.id == selected || s.id == target
          ? 7
          : s.production == Production.upgrade
          ? 5.5
          : 0);

  /// All texts on the map, placed on [MapCamera.sheet]: only the zoom may
  /// change where they are, or they would jump while the map is moved.
  /// Whoever calls this has to dispose them.
  List<MapLabel> placeLabels() {
    final stars = view.stars.values;
    Offset at(StarView s) => camera.toSheet(s.x, s.y);
    final ways = [for (final f in view.fleets) ?_wayOf(f, at)];
    final placer = LabelPlacer(
      stars: [
        for (final s in stars)
          Rect.fromCircle(center: at(s), radius: _radius(s)),
        for (final b in view.blips)
          Rect.fromCircle(
            center: camera.toSheet(b.x, b.y),
            radius: _blipRadius(b),
          ),
      ],
      lines: [
        for (final w in ways) (w.start, w.end),
        if (view.stars[selected] case final from?)
          if (view.stars[target] case final to?) (at(from), at(to)),
      ],
    );
    for (final s in stars) {
      placer.addShips(_shipsText(s), at(s), _reach(s));
    }
    void name(StarView s, {required bool chosen}) => placer.addName(
      _text(s.name, _inkOf(s), 11),
      at(s),
      _reach(s),
      chosen: chosen,
    );
    bool isChosen(StarView s) => s.id == selected || s.id == target;
    for (final s in stars.where(isChosen)) {
      name(s, chosen: true);
    }
    for (final w in ways) {
      placer.addFleet(
        _text('${shipsShort(w.fleet.force)} · ', Colors.white, 12),
        _text('${w.fleet.arrives - view.round}', Colors.white, 12),
        w.here,
        w.end,
        w.planned ? 0.5 : 0.25,
        colorOf(w.fleet.owner),
      );
    }
    for (final b in view.blips) {
      placer.addBlip(
        _text(blipShips(b.size), colorOf(b.owner), 12, bold: true),
        camera.toSheet(b.x, b.y),
        _blipRadius(b),
      );
    }
    // Small maps would be full of names, unless there are only a few stars.
    if (camera.scale > 0.45 || view.stars.length <= 12) {
      for (final s in stars.where((s) => !isChosen(s))) {
        name(s, chosen: false);
      }
    }
    return placer.labels;
  }

  Color _inkOf(StarView s) => s.inSight ? Colors.white : Colors.white54;

  TextPainter _shipsText(StarView star) {
    final counted = star.counted;
    final exact = counted == null || star.owner == null;
    final ships = switch (star.force) {
      null => '?',
      final f when exact => shipsShort(f),
      final f => '(${shipsShort(f)})',
    };
    return _text(ships, _inkOf(star), 14, bold: true);
  }

  /// Where a fleet is and goes, or null if a star is unknown.
  ({Fleet fleet, Offset start, Offset here, Offset end, bool planned})? _wayOf(
    Fleet fleet,
    Offset Function(StarView) at,
  ) {
    final from = view.stars[fleet.from], to = view.stars[fleet.to];
    if (from == null || to == null) return null;
    final start = at(from), end = at(to);
    final way =
        (view.round - fleet.departed) / (fleet.arrives - fleet.departed);
    return (
      fleet: fleet,
      start: start,
      here: Offset.lerp(start, end, way)!,
      end: end,
      planned: fleet.departed == view.round,
    );
  }

  void _paintSight(Canvas canvas) {
    if (!view.config.fog || view.winner != null) return;
    var area = Path();
    for (final s in view.lookouts) {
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
    _paintBatteries(canvas, star, at, radius);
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
    if (goals.contains(star.id)) {
      const parts = 8;
      for (var i = 0; i < parts; i++) {
        canvas.drawArc(
          Rect.fromCircle(center: at, radius: radius + 5),
          i * 2 * math.pi / parts,
          math.pi / parts,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..color = const Color(0xFFFFD54F),
        );
      }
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
  }

  /// A dot for each battery on the rim.
  void _paintBatteries(Canvas canvas, StarView star, Offset at, double radius) {
    for (var i = 0; i < star.batteries; i++) {
      final place = at + Offset.fromDirection(math.pi / 4 - i * 0.62, radius);
      canvas
        ..drawCircle(place, 3.8, Paint()..color = space)
        ..drawCircle(place, 2.4, Paint()..color = const Color(0xFFFFD54F));
    }
  }

  static double _blipRadius(Blip blip) => 5 + blip.size.index * 1.5;

  /// A diamond, and a trail from where it was seen before.
  void _paintBlip(Canvas canvas, Blip blip) {
    final color = colorOf(blip.owner);
    final at = camera.toScreen(blip.x, blip.y);
    if (blip.before case (:final x, :final y)) {
      final from = camera.toScreen(x, y);
      for (var i = 1; i < 7; i++) {
        canvas.drawCircle(
          Offset.lerp(from, at, i / 7)!,
          1.6,
          Paint()..color = color.withValues(alpha: 0.25 + i * 0.08),
        );
      }
    }
    final radius = _blipRadius(blip);
    final shape = Path()
      ..addPolygon([
        at - Offset(0, radius),
        at + Offset(radius, 0),
        at + Offset(0, radius),
        at - Offset(radius, 0),
      ], true);
    canvas
      ..drawPath(shape, Paint()..color = color)
      ..drawPath(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = Colors.white,
      );
  }

  /// A dotted line, brighter while it is in use, that thickens to its target.
  void _paintTransfer(Canvas canvas, StarView star) {
    final to = view.stars[star.transfer?.to];
    if (to == null) return;
    final start = _at(star), way = _at(to) - start;
    final paint = Paint()
      ..color = colorOf(star.owner)
          .withValues(alpha: to.owner == star.owner ? 0.9 : 0.35);
    final dots = way.distance ~/ 9;
    for (var i = 1; i < dots; i++) {
      canvas.drawCircle(start + way * (i / dots), 1 + 1.6 * i / dots, paint);
    }
  }

  void _paintFleet(Canvas canvas, Fleet fleet) {
    final way = _wayOf(fleet, _at);
    if (way == null) return;
    final color = colorOf(fleet.owner);
    canvas.drawLine(
      way.start,
      way.end,
      Paint()
        ..strokeWidth = 1
        ..color = color.withValues(alpha: 0.35),
    );
    _arrow(canvas, way.here, way.end, color, way.planned ? 2.5 : 2);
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

  static TextPainter _text(
    String text,
    Color color,
    double size, {
    bool bold = false,
  }) => TextPainter(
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

  @override
  bool shouldRepaint(MapPainter old) =>
      old.view != view || old.selected != selected || old.target != target;
}
