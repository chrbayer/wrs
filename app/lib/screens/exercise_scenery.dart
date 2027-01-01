part of 'scenery.dart';

/// The place of an exercise, for any size.
class ExerciseScenery extends StatelessWidget {
  const ExerciseScenery(this.exercise, {super.key});
  final Exercise exercise;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _ExercisePainter(exercise),
      ),
    ),
  );
}

const _blue = Color(0xFF4DA3FF), _red = Color(0xFFFF6B5E);
const _green = Color(0xFF5BD66F), _grey = Color(0xFF7C8596);
const _gold = Color(0xFFFFD54F);

class _ExercisePainter extends _SpacePainter {
  const _ExercisePainter(this.exercise);
  final Exercise exercise;

  @override
  void paint(Canvas canvas, Size size) =>
      _ExercisePlace(this, canvas, size, exercise).paint();

  @override
  bool shouldRepaint(_ExercisePainter old) => old.exercise != exercise;
}

/// Places are counted from the middle sideways, in heights of the picture, or
/// less where it is narrow: what matters lies within 0.87 to each side.
class _Place {
  _Place(this.p, this.canvas, this.size) : h = size.height, w = size.width {
    u = math.min(h, w / 1.75);
  }
  final _SpacePainter p;
  final Canvas canvas;
  final Size size;
  final double w, h;

  /// The unit for widths and sizes.
  late final double u;

  Offset at(double x, double y) => Offset(w / 2 + x * u, y * h);

  // ------------------------------------------------------------- The tools

  void sky(Color middle, Color low) {
    p._sky(canvas, size, [space, middle, low]);
    p._stars(canvas, size);
  }

  void glow(double x, double y, double radius, Color color) => p._glow(
    canvas,
    at(x, y),
    radius * u,
    [color, color.withValues(alpha: 0)],
  );

  void sun(double x, double y, double big) => p._sun(canvas, at(x, y), big * u);

  void planet(
    double x,
    double y,
    double radius,
    Color color, {
    required Offset light,
    bool ring = false,
  }) => p._planet(
    canvas,
    at(x, y),
    radius * u,
    at(light.dx, light.dy),
    color: Color.lerp(color, Colors.black, 0.25)!,
    hasRing: ring,
  );

  /// Ships that fly from [from] towards [to], each at its place and size.
  void fly(
    Offset from,
    Offset to,
    Color color,
    List<(double, double, double)> places, {
    bool bombers = false,
  }) {
    final way = (to - from).direction;
    for (final (x, y, big) in places) {
      (bombers ? paintBomber : paintFighter)(
        canvas,
        at(x, y),
        big * u,
        way,
        color,
      );
    }
  }

  void shot(Offset from, Offset to, Color color) =>
      p._shot(canvas, at(from.dx, from.dy), at(to.dx, to.dy), color, u * 1.3);

  void hit(double x, double y, double radius) {
    glow(x, y, radius, const Color(0xCCFF8A3C));
    glow(x, y, radius * 0.5, const Color(0xFFFFF0C0));
  }

  /// A dotted way, as on the map.
  void dots(Offset from, Offset bend, Offset to, Color color) {
    final a = at(from.dx, from.dy), b = at(to.dx, to.dy);
    final c = at(bend.dx, bend.dy);
    const count = 26;
    for (var i = 0; i <= count; i++) {
      final t = i / count;
      canvas.drawCircle(
        a * ((1 - t) * (1 - t)) + c * (2 * t * (1 - t)) + b * (t * t),
        math.max(0.8, u * 0.009),
        Paint()..color = color.withValues(alpha: 0.75),
      );
    }
  }

  /// Rings around a goal.
  void mark(double x, double y, double radius) {
    for (final (size, alpha) in const [(1.0, 0.9), (1.25, 0.35)]) {
      canvas.drawCircle(
        at(x, y),
        radius * size * u,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.2, u * 0.013)
          ..color = _gold.withValues(alpha: alpha),
      );
    }
  }

  /// Batteries on the rim of a planet, which look away from it.
  void batteries(
    double x,
    double y,
    double radius,
    double first,
    double step,
    int count,
  ) {
    for (var i = 0; i < count; i++) {
      final way = first + i * step;
      canvas
        ..save()
        ..translate(at(x, y).dx, at(x, y).dy)
        ..rotate(way)
        ..translate(radius * u * 0.98, 0)
        ..scale(u * 0.05)
        ..drawRect(
          const Rect.fromLTWH(0.4, -0.18, 1.5, 0.36),
          Paint()..color = const Color(0xFFB9C2D2),
        )
        ..drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-0.3, -0.8, 0.95, 1.6),
            const Radius.circular(0.3),
          ),
          Paint()..color = const Color(0xFF59647A),
        )
        ..drawCircle(const Offset(0.2, 0), 0.3, Paint()..color = _gold)
        ..restore();
    }
  }
}

class _ExercisePlace extends _Place {
  _ExercisePlace(super.p, super.canvas, super.size, this.exercise);
  final Exercise exercise;

  void paint() => switch (exercise) {
    Exercise.firstFleet => _firstFleet(),
    Exercise.growth => _growth(),
    Exercise.supply => _supply(),
    Exercise.firstEnemy => _firstEnemy(),
    Exercise.inFog => _inFog(),
    Exercise.fortress => _fortress(),
    Exercise.longRoad => _longRoad(),
    Exercise.unrest => _unrest(),
    Exercise.partners => _partners(),
  };

  // ------------------------------------------------------- The basic rules

  /// The first ships leave home for a world that belongs to nobody.
  void _firstFleet() {
    sky(const Color(0xFF10264A), const Color(0xFF6B4630));
    const light = Offset(-0.1, 1.1);
    sun(-0.1, 1.02, 0.95);
    planet(-0.72, 0.86, 0.44, _blue, light: light, ring: true);
    planet(0.62, 0.3, 0.13, _grey, light: light);
    mark(0.62, 0.3, 0.18);
    planet(1.5, 0.62, 0.09, _grey, light: light);
    const from = Offset(-0.5, 0.55), to = Offset(0.62, 0.3);
    dots(from, const Offset(0, 0.3), to, _blue);
    fly(from, to, _blue, const [
      (0.16, 0.42, 0.13),
      (-0.08, 0.34, 0.09),
      (-0.06, 0.56, 0.09),
      (-0.3, 0.42, 0.065),
    ]);
  }

  /// A shipyard around a world that grows.
  void _growth() {
    sky(const Color(0xFF132646), const Color(0xFF2B2450));
    const light = Offset(-1.1, 0.1);
    sun(-1.35, 0.16, 0.7);
    planet(0, 1.02, 0.62, _blue, light: light);
    // Towns on the dark side.
    final random = math.Random(5);
    for (var i = 0; i < 46; i++) {
      final way = -math.pi * (0.12 + 0.5 * random.nextDouble());
      final far = 0.6 * math.sqrt(0.35 + 0.6 * random.nextDouble());
      canvas.drawCircle(
        at(far * math.cos(way), 1.02 + far * math.sin(way)),
        u * (0.004 + 0.006 * random.nextDouble()),
        Paint()..color = const Color(0xFFFFE2A0),
      );
    }
    final beam = Paint()
      ..color = const Color(0xFF9DB0CC)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(1.2, u * 0.014);
    // The dock, and the next ship within.
    for (final x in const [-0.3, -0.1, 0.1, 0.3]) {
      canvas.drawLine(at(x, 0.1), at(x, 0.37), beam);
    }
    for (final y in const [0.1, 0.37]) {
      canvas.drawLine(at(-0.38, y), at(0.38, y), beam);
    }
    for (final x in const [-0.3, -0.1, 0.1]) {
      canvas.drawLine(
        at(x, 0.1),
        at(x + 0.2, 0.16),
        Paint()
          ..color = const Color(0x809DB0CC)
          ..strokeWidth = math.max(1, u * 0.007),
      );
    }
    paintFighter(canvas, at(0.03, 0.25), u * 0.17, 0, _blue);
    for (final (x, y) in const [(-0.1, 0.33), (0.1, 0.17), (0.2, 0.3)]) {
      hit(x, y, 0.045);
    }
    fly(Offset.zero, const Offset(1, -0.3), _blue, const [
      (0.66, 0.3, 0.085),
      (0.9, 0.2, 0.07),
      (1.14, 0.12, 0.055),
    ]);
  }

  /// Ships from all worlds gather at the one near the front.
  void _supply() {
    sky(const Color(0xFF10233F), const Color(0xFF1F2B4D));
    const light = Offset(0.1, -0.6);
    glow(0.66, 0.35, 0.55, const Color(0x40C2553D));
    const front = Offset(0.16, 0.56);
    for (final (x, y, r) in const [
      (-0.74, 0.24, 0.13),
      (-0.66, 0.82, 0.15),
      (-1.6, 0.5, 0.12),
    ]) {
      dots(Offset(x, y), Offset(x / 2, y * 0.9), front, _blue);
      planet(x, y, r, _blue, light: light);
    }
    planet(0.16, 0.56, 0.2, _blue, light: light, ring: true);
    planet(0.68, 0.26, 0.15, _grey, light: light);
    mark(0.68, 0.26, 0.2);
    fly(const Offset(-0.74, 0.24), front, _blue, const [
      (-0.46, 0.3, 0.07),
      (-0.22, 0.38, 0.07),
    ]);
    fly(const Offset(-0.66, 0.82), front, _blue, const [
      (-0.38, 0.75, 0.07),
      (-0.14, 0.67, 0.07),
    ]);
    fly(const Offset(-1.6, 0.5), front, _blue, const [
      (-1.25, 0.49, 0.07),
      (-0.98, 0.51, 0.07),
    ]);
  }

  /// Two fleets meet between their homes.
  void _firstEnemy() {
    sky(const Color(0xFF1C2145), const Color(0xFF46233A));
    const light = Offset(0, -0.3);
    glow(-0.8, 0.6, 0.8, const Color(0x334DA3FF));
    glow(0.8, 0.4, 0.8, const Color(0x40FF6B5E));
    planet(-1.0, 0.95, 0.42, _blue, light: light);
    planet(1.0, 0.1, 0.34, _red, light: light);
    const left = Offset(-0.5, 0.64), right = Offset(0.5, 0.36);
    shot(const Offset(-0.24, 0.56), const Offset(0.34, 0.36), _blue);
    shot(const Offset(-0.34, 0.78), const Offset(0.5, 0.56), _blue);
    shot(const Offset(0.3, 0.2), const Offset(-0.34, 0.4), _red);
    hit(0.32, 0.38, 0.12);
    fly(left, right, _blue, const [
      (-0.3, 0.58, 0.14),
      (-0.52, 0.42, 0.1),
      (-0.44, 0.82, 0.1),
      (-0.7, 0.62, 0.08),
    ]);
    fly(right, left, _red, const [
      (0.36, 0.38, 0.12),
      (0.44, 0.18, 0.09),
      (0.58, 0.56, 0.09),
    ]);
  }

  /// Something red behind the clouds, and the radar that looks for it.
  void _inFog() {
    sky(const Color(0xFF1B2440), const Color(0xFF2E3550));
    const light = Offset(-0.8, 0.2);
    planet(0.56, 0.42, 0.2, _red, light: light);
    final random = math.Random(21);
    for (var i = 0; i < 34; i++) {
      final x = -0.05 + 2.4 * random.nextDouble();
      glow(
        x,
        random.nextDouble(),
        0.22 + 0.24 * random.nextDouble(),
        Color.lerp(
          const Color(0xFF6E7C9C),
          const Color(0xFF8C7FA8),
          random.nextDouble(),
        )!.withValues(alpha: 0.3),
      );
    }
    planet(-0.76, 0.62, 0.17, _blue, light: const Offset(-1.4, 0));
    for (final (radius, alpha) in const [
      (0.34, 0.6),
      (0.56, 0.4),
      (0.8, 0.22),
    ]) {
      canvas.drawCircle(
        at(-0.76, 0.62),
        radius * u,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1, u * 0.01)
          ..color = _blue.withValues(alpha: alpha),
      );
    }
    // What the radar has found.
    for (final (x, y) in const [(-0.18, 0.34), (-0.1, 0.72)]) {
      final c = at(x, y), r = u * 0.045;
      canvas.drawPath(
        Path()..addPolygon([
          c - Offset(0, r),
          c + Offset(r, 0),
          c + Offset(0, r),
          c - Offset(r, 0),
        ], true),
        Paint()..color = _red,
      );
    }
    fly(Offset.zero, const Offset(1, -0.15), _blue, const [(-0.42, 0.5, 0.1)]);
  }

  // ------------------------------------------------------ The standard rules

  /// Bombers against a world full of batteries.
  void _fortress() {
    sky(const Color(0xFF1A1F38), const Color(0xFF4A2E2A));
    const light = Offset(-0.6, -0.2);
    planet(0.62, 0.78, 0.42, _grey, light: light);
    batteries(0.62, 0.78, 0.42, -math.pi * 0.98, 0.36, 5);
    shot(const Offset(0.2, 0.52), const Offset(-0.16, 0.12), _gold);
    shot(const Offset(0.38, 0.38), const Offset(0.14, 0.06), _gold);
    hit(0.24, 0.54, 0.13);
    const from = Offset(-0.7, 0.3), to = Offset(0.3, 0.58);
    fly(from, to, _blue, const [
      (-0.34, 0.44, 0.16),
      (-0.66, 0.24, 0.12),
      (-0.68, 0.66, 0.12),
    ], bombers: true);
    fly(from, to, _blue, const [
      (-0.06, 0.3, 0.075),
      (-0.1, 0.72, 0.075),
      (-1.0, 0.42, 0.07),
      (-1.2, 0.68, 0.07),
    ]);
  }

  /// A far goal, and worlds to rest on the way.
  void _longRoad() {
    sky(const Color(0xFF14213F), const Color(0xFF35284F));
    const light = Offset(0.9, -0.2);
    sun(0.72, 0.14, 0.4);
    const end = Offset(0.52, 0.24);
    dots(const Offset(-0.9, 0.95), const Offset(0.5, 0.85), end, _blue);
    planet(-0.96, 0.98, 0.36, _blue, light: light);
    planet(0.02, 0.86, 0.12, _blue, light: light);
    planet(0.42, 0.62, 0.075, _blue, light: light);
    planet(0.52, 0.24, 0.05, _grey, light: light);
    mark(0.52, 0.24, 0.085);
    // The farther, the smaller and the more tired.
    for (final (x, y, big, way, left) in const [
      (-0.36, 0.72, 0.14, -0.1, 1.0),
      (-0.14, 0.62, 0.1, -0.15, 0.85),
      (0.1, 0.56, 0.075, -0.3, 0.65),
      (0.26, 0.46, 0.05, -0.6, 0.45),
    ]) {
      paintFighter(
        canvas,
        at(x, y),
        big * u,
        way,
        Color.lerp(_grey, _blue, left)!,
      );
    }
  }

  /// Fires on an own world, and ships that come to help.
  void _unrest() {
    sky(const Color(0xFF241A35), const Color(0xFF4A1F22));
    const light = Offset(-0.2, -0.4);
    planet(0.3, 0.86, 0.5, _blue, light: light);
    final random = math.Random(3);
    for (var i = 0; i < 13; i++) {
      final way = -math.pi * (0.1 + 0.8 * random.nextDouble());
      final far = 0.5 * math.sqrt(random.nextDouble()) * 0.94;
      hit(
        0.3 + far * math.cos(way),
        0.86 + far * math.sin(way),
        0.04 + 0.07 * random.nextDouble(),
      );
    }
    // Smoke that drifts away.
    for (final (x, y, r) in const [
      (0.36, 0.3, 0.12),
      (0.46, 0.2, 0.15),
      (0.6, 0.1, 0.19),
    ]) {
      glow(x, y, r, const Color(0x80343040));
    }
    planet(1.35, 0.3, 0.12, _blue, light: light);
    planet(-1.25, 0.76, 0.14, _blue, light: light);
    hit(-1.2, 0.68, 0.06);
    fly(const Offset(-0.9, 0.2), const Offset(0.1, 0.5), _blue, const [
      (-0.24, 0.38, 0.12),
      (-0.5, 0.18, 0.09),
      (-0.52, 0.46, 0.09),
      (-0.76, 0.26, 0.07),
    ]);
  }

  /// Blue and green, side by side.
  void _partners() {
    sky(const Color(0xFF12283F), const Color(0xFF1F3B3A));
    const light = Offset(0, -0.3);
    glow(-0.9, 0.2, 0.7, const Color(0x404DA3FF));
    glow(-0.9, 0.9, 0.7, const Color(0x335BD66F));
    planet(-1.1, 0.16, 0.24, _blue, light: light);
    planet(-1.05, 0.9, 0.24, _green, light: const Offset(-0.4, 0));
    planet(0.64, 0.5, 0.21, _grey, light: const Offset(0.1, 0));
    mark(0.64, 0.5, 0.27);
    const goal = Offset(0.6, 0.5);
    fly(const Offset(-0.7, 0.2), goal, _blue, const [
      (0.14, 0.36, 0.12),
      (-0.16, 0.18, 0.09),
      (-0.22, 0.38, 0.09),
      (-0.5, 0.24, 0.07),
    ]);
    fly(const Offset(-0.7, 0.8), goal, _green, const [
      (0.14, 0.64, 0.12),
      (-0.16, 0.82, 0.09),
      (-0.22, 0.62, 0.09),
      (-0.5, 0.76, 0.07),
    ]);
  }
}
