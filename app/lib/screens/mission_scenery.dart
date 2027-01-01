part of 'scenery.dart';

/// The place of a mission, for any size.
class MissionScenery extends StatelessWidget {
  const MissionScenery(this.mission, {super.key});
  final Mission mission;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _MissionPainter(mission),
      ),
    ),
  );
}

class _MissionPainter extends _SpacePainter {
  const _MissionPainter(this.mission);
  final Mission mission;

  @override
  void paint(Canvas canvas, Size size) =>
      _MissionPlace(this, canvas, size, mission).paint();

  @override
  bool shouldRepaint(_MissionPainter old) => old.mission != mission;
}

const _flame = Color(0xFFFFE3A0), _stone = Color(0xFF0B1020);

class _MissionPlace extends _Place {
  _MissionPlace(super.p, super.canvas, super.size, this.mission);
  final Mission mission;

  void paint() => switch (mission) {
    Mission.silence => _silence(),
    Mission.brigg => _brigg(),
    Mission.passage => _passage(),
    Mission.hunger => _hunger(),
    Mission.oriel => _oriel(),
    Mission.skarn => _skarn(),
    Mission.nightfall => _nightfall(),
  };

  /// A hill in front, highest at [x].
  void _hill(double x, double top, double wide, Color color) {
    final a = at(x - wide, 1.02), b = at(x + wide, 1.02), c = at(x, top);
    canvas.drawPath(
      Path()
        ..moveTo(a.dx, a.dy)
        ..cubicTo(
          at(x - wide * 0.5, 0).dx,
          a.dy,
          c.dx - wide * 0.45 * u,
          c.dy,
          c.dx,
          c.dy,
        )
        ..cubicTo(
          c.dx + wide * 0.45 * u,
          c.dy,
          at(x + wide * 0.5, 0).dx,
          b.dy,
          b.dx,
          b.dy,
        )
        ..close(),
      Paint()..color = color,
    );
  }

  /// A tower that stands on ([x], [foot]), with its light on or off.
  void _beacon(double x, double foot, double tall, {required bool isLit}) {
    final base = at(x, foot), t = tall * u;
    final lamp = base - Offset(0, t);
    if (isLit) {
      p._glow(canvas, lamp, t * 1.5, [
        _flame.withValues(alpha: 0.55),
        _flame.withValues(alpha: 0),
      ]);
      for (final side in const [-1, 1]) {
        canvas.drawPath(
          Path()..addPolygon([
            lamp,
            lamp + Offset(side * t * 3.2, -t * 0.75),
            lamp + Offset(side * t * 3.2, -t * 0.15),
          ], true),
          Paint()
            ..shader = ui.Gradient.linear(
              lamp,
              lamp + Offset(side * t * 3.2, 0),
              [_flame.withValues(alpha: 0.5), _flame.withValues(alpha: 0)],
            ),
        );
      }
    }
    final wall = Paint()
      ..color = isLit ? const Color(0xFF3A4560) : const Color(0xFF222B40);
    canvas
      ..drawPath(
        Path()..addPolygon([
          base + Offset(-t * 0.15, t * 0.06),
          base + Offset(t * 0.15, t * 0.06),
          lamp + Offset(t * 0.075, t * 0.12),
          lamp + Offset(-t * 0.075, t * 0.12),
        ], true),
        wall,
      )
      ..drawRect(
        Rect.fromCenter(
          center: lamp + Offset(0, t * 0.12),
          width: t * 0.26,
          height: t * 0.045,
        ),
        wall,
      )
      ..drawRect(
        Rect.fromCenter(center: lamp, width: t * 0.13, height: t * 0.2),
        Paint()..color = isLit ? _flame : const Color(0xFF141A2A),
      )
      ..drawPath(
        Path()..addPolygon([
          lamp + Offset(-t * 0.12, -t * 0.1),
          lamp + Offset(t * 0.12, -t * 0.1),
          lamp + Offset(0, -t * 0.22),
        ], true),
        wall,
      );
  }

  void _mist(int seed, double from, double to, Color color, int count) {
    final random = math.Random(seed);
    for (var i = 0; i < count; i++) {
      glow(
        -1.8 + 3.6 * random.nextDouble(),
        from + (to - from) * random.nextDouble(),
        0.2 + 0.25 * random.nextDouble(),
        color,
      );
    }
  }

  /// A dark tower in the mist, and somebody who looks for it.
  void _silence() {
    sky(const Color(0xFF14203A), const Color(0xFF2C3A52));
    planet(0.62, 0.24, 0.13, _red, light: const Offset(1.4, -0.4));
    _mist(4, 0.1, 0.8, const Color(0x266E7C9C), 18);
    _hill(1.1, 0.72, 1.1, const Color(0xFF182238));
    _hill(0.1, 0.8, 1.9, _stone);
    final ship = at(-0.56, 0.3);
    canvas.drawPath(
      Path()..addPolygon([ship, at(-0.02, 0.36), at(0.3, 0.84)], true),
      Paint()
        ..shader = ui.Gradient.linear(ship, at(0.16, 0.66), const [
          Color(0x90CFE6FF),
          Color(0x10CFE6FF),
        ]),
    );
    _beacon(0.1, 0.82, 0.42, isLit: false);
    fly(const Offset(-1, 0.2), const Offset(0.1, 0.5), _blue, const [
      (-0.6, 0.28, 0.13),
      (-0.84, 0.14, 0.08),
    ]);
    _mist(9, 0.8, 1.0, const Color(0x306E7C9C), 14);
  }

  /// The gate, with fleets from both sides.
  void _brigg() {
    sky(const Color(0xFF1B2448), const Color(0xFF5A2A34));
    const light = Offset(0, -0.5);
    glow(-1, 0.3, 0.8, const Color(0x40FF6B5E));
    glow(1, 0.3, 0.8, const Color(0x40FF6B5E));
    planet(0, 1.12, 0.6, _blue, light: light);
    batteries(0, 1.12, 0.6, -math.pi * 0.8, math.pi * 0.2, 4);
    _beacon(0, 0.54, 0.3, isLit: true);
    shot(const Offset(-0.36, 0.64), const Offset(-0.66, 0.34), _gold);
    shot(const Offset(0.36, 0.64), const Offset(0.62, 0.3), _gold);
    shot(const Offset(-0.6, 0.2), const Offset(-0.24, 0.56), _red);
    hit(0.64, 0.28, 0.13);
    const middle = Offset(0, 0.7);
    fly(const Offset(-1, 0.2), middle, _red, const [
      (-0.68, 0.2, 0.12),
      (-0.86, 0.42, 0.09),
      (-0.98, 0.12, 0.08),
      (-1.3, 0.3, 0.07),
    ]);
    fly(const Offset(1, 0.2), middle, _red, const [
      (0.7, 0.3, 0.12),
      (0.84, 0.12, 0.09),
      (0.94, 0.46, 0.08),
      (1.3, 0.24, 0.07),
    ]);
  }

  /// A long column between barren rocks.
  void _passage() {
    sky(const Color(0xFF0B1428), const Color(0xFF14172E));
    const light = Offset(1.6, -0.2);
    glow(0.9, 0.2, 0.6, const Color(0x40C2553D));
    planet(-1.0, 0.98, 0.34, _blue, light: light);
    for (final (x, y, r) in const [
      (-0.36, 0.38, 0.05),
      (0.06, 0.74, 0.065),
      (0.4, 0.34, 0.045),
      (-1.3, 0.24, 0.03),
      (1.3, 0.8, 0.05),
    ]) {
      planet(x, y, r, _grey, light: light);
    }
    const from = Offset(-0.74, 0.74), to = Offset(0.74, 0.2);
    dots(from, const Offset(0.1, 0.62), to, _blue);
    fly(from, to, _blue, const [
      (0.16, 0.48, 0.085),
      (0, 0.54, 0.07),
      (-0.16, 0.58, 0.06),
      (-0.31, 0.63, 0.05),
      (-0.45, 0.67, 0.042),
    ]);
    planet(0.74, 0.2, 0.1, _red, light: light);
    // The dock around the shipyard.
    final beam = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, u * 0.01)
      ..color = const Color(0xFFB98A86);
    canvas.drawOval(
      Rect.fromCenter(center: at(0.74, 0.2), width: 0.36 * u, height: 0.1 * u),
      beam,
    );
  }

  /// A town with empty stores, and the first ships with grain.
  void _hunger() {
    sky(const Color(0xFF26304F), const Color(0xFF8A5538));
    sun(0.5, 0.86, 0.6);
    planet(-0.7, 0.2, 0.1, _blue, light: const Offset(0.5, 0.9));
    _hill(-0.2, 0.84, 2.6, _stone);
    final random = math.Random(12);
    final wall = Paint()..color = _stone;
    final lamp = Paint()..color = const Color(0xFFFFC76B);
    for (var x = -1.9; x < 1.9; x += 0.1) {
      final top = 0.66 + 0.16 * random.nextDouble();
      canvas.drawRect(Rect.fromPoints(at(x, top), at(x + 0.085, 1)), wall);
      for (var y = top + 0.04; y < 0.96; y += 0.05) {
        if (random.nextDouble() > 0.28) continue;
        canvas.drawRect(
          Rect.fromCenter(
            center: at(x + 0.02 + 0.045 * random.nextDouble(), y),
            width: u * 0.015,
            height: u * 0.02,
          ),
          lamp,
        );
      }
    }
    // The stores.
    final store = Paint()..color = const Color(0xFF1A2238);
    for (final x in const [-0.62, -0.42, -0.22]) {
      canvas
        ..drawRect(Rect.fromPoints(at(x - 0.08, 0.6), at(x + 0.08, 1)), store)
        ..drawOval(
          Rect.fromCenter(center: at(x, 0.6), width: 0.16 * u, height: 0.1 * u),
          store,
        );
    }
    for (final (x, y, big) in const [
      (0.0, 0.3, 0.2),
      (0.44, 0.18, 0.13),
      (0.78, 0.3, 0.1),
    ]) {
      _trader(x, y, big, _blue);
    }
  }

  /// A round freighter that flies to the left, with a [lamp] at its bow.
  void _trader(
    double x,
    double y,
    double big,
    Color color, {
    bool lamp = false,
  }) {
    final s = big * u, c = at(x, y);
    if (lamp) {
      p._glow(canvas, c - Offset(s * 0.95, 0), s * 1.5, const [
        Color(0xCCFFFFFF),
        Color(0x00FFFFFF),
      ]);
    }
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..scale(s);
    final hull = Paint()..color = Color.lerp(color, _stone, 0.55)!;
    canvas
      ..drawRRect(
        RRect.fromLTRBR(-0.85, -0.17, 0.75, 0.15, const Radius.circular(0.16)),
        hull,
      )
      ..drawRect(const Rect.fromLTRB(0.7, -0.11, 0.9, 0.09), hull);
    for (var i = 0; i < 4; i++) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          -0.5 + i * 0.3,
          -0.3,
          -0.25 + i * 0.3,
          0.26,
          const Radius.circular(0.05),
        ),
        Paint()..color = Color.lerp(color, Colors.white, i.isEven ? 0.1 : 0.3)!,
      );
    }
    canvas
      ..drawCircle(const Offset(0.95, 0), 0.1, Paint()..color = _gold)
      ..drawCircle(
        const Offset(-0.85, 0),
        lamp ? 0.1 : 0.05,
        Paint()..color = Colors.white,
      )
      ..restore();
  }

  /// A white lamp comes to meet the fleet.
  void _oriel() {
    sky(const Color(0xFF123048), const Color(0xFF1E4A48));
    const light = Offset(-0.3, -0.4);
    planet(0.96, 0.84, 0.46, _green, light: light, ring: true);
    planet(-1.1, 0.2, 0.16, _blue, light: light);
    _trader(0.2, 0.44, 0.34, _green, lamp: true);
    fly(const Offset(1, 0.3), const Offset(-1, 0.3), _green, const [
      (0.66, 0.24, 0.08),
      (0.82, 0.38, 0.07),
    ]);
    fly(const Offset(-1, 0.6), const Offset(0.2, 0.44), _blue, const [
      (-0.48, 0.54, 0.13),
      (-0.68, 0.36, 0.085),
      (-0.66, 0.76, 0.085),
    ]);
  }

  /// A fortress behind two bars, and the bombers that come for it.
  void _skarn() {
    sky(const Color(0xFF241C38), const Color(0xFF4A2430));
    const light = Offset(-1.4, -0.4);
    glow(0.44, 0.5, 0.9, const Color(0x40FF6B5E));
    for (final (rx, ry, alpha) in const [(0.5, 0.17, 0.9), (0.62, 0.22, 0.4)]) {
      canvas.drawArc(
        Rect.fromCenter(
          center: at(0.42, 0.5),
          width: rx * 2 * u,
          height: ry * 2 * u,
        ),
        math.pi,
        math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = u * 0.022
          ..color = const Color(0xFFB98A86).withValues(alpha: alpha),
      );
    }
    planet(0.42, 0.5, 0.27, _red, light: light);
    batteries(0.42, 0.5, 0.27, math.pi * 0.7, math.pi * 0.15, 5);
    for (final (rx, ry, alpha) in const [(0.5, 0.17, 0.9), (0.62, 0.22, 0.4)]) {
      canvas.drawArc(
        Rect.fromCenter(
          center: at(0.42, 0.5),
          width: rx * 2 * u,
          height: ry * 2 * u,
        ),
        0,
        math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = u * 0.022
          ..color = const Color(0xFFB98A86).withValues(alpha: alpha),
      );
    }
    planet(-0.14, 0.16, 0.08, _red, light: light);
    batteries(-0.14, 0.16, 0.08, math.pi * 0.8, math.pi * 0.3, 2);
    planet(-0.1, 0.88, 0.08, _red, light: light);
    batteries(-0.1, 0.88, 0.08, math.pi * 0.8, math.pi * 0.3, 2);
    shot(const Offset(0.1, 0.44), const Offset(-0.4, 0.4), _gold);
    shot(const Offset(-0.22, 0.2), const Offset(-0.56, 0.34), _gold);
    hit(-0.44, 0.38, 0.08);
    fly(const Offset(-1, 0.6), const Offset(0.42, 0.5), _blue, const [
      (-0.5, 0.58, 0.15),
      (-0.76, 0.4, 0.11),
      (-0.78, 0.78, 0.11),
    ], bombers: true);
    fly(const Offset(-1, 0.6), const Offset(0.42, 0.5), _blue, const [
      (-1.1, 0.56, 0.08),
      (-1.3, 0.7, 0.07),
    ]);
  }

  /// A dying sun over ice, and two fleets side by side.
  void _nightfall() {
    sky(const Color(0xFF151A30), const Color(0xFF39202C));
    const light = Offset(0.2, 0.3);
    glow(0.2, 0.34, 0.75, const Color(0x66B5382E));
    canvas.drawCircle(
      at(0.2, 0.34),
      0.2 * u,
      Paint()
        ..shader = ui.Gradient.radial(
          at(0.2, 0.34),
          0.2 * u,
          const [Color(0xFFFF9A5C), Color(0xFFC2402F), Color(0xFF6B1F24)],
          const [0, 0.6, 1],
        ),
    );
    final random = math.Random(3);
    for (var i = 0; i < 9; i++) {
      canvas.drawCircle(
        at(
          0.2 + 0.14 * (random.nextDouble() * 2 - 1),
          0.34 + 0.11 * (random.nextDouble() * 2 - 1),
        ),
        u * (0.008 + 0.018 * random.nextDouble()),
        Paint()..color = const Color(0x80401018),
      );
    }
    planet(0.74, 0.2, 0.07, const Color(0xFFBFD6EA), light: light);
    // Ice with a few lights that are left.
    _hill(0.9, 0.72, 1.3, const Color(0xFF5E7390));
    _hill(-0.5, 0.82, 1.8, const Color(0xFF93AAC4));
    _hill(0.4, 0.9, 2.4, const Color(0xFFC6D6E6));
    for (final x in const [0.66, 0.72, 0.8, 0.87]) {
      canvas.drawRect(
        Rect.fromPoints(at(x, 0.72), at(x + 0.045, 0.82)),
        Paint()..color = const Color(0xFF2A3448),
      );
      hit(x + 0.022, 0.77, 0.018);
    }
    const goal = Offset(0.7, 0.5);
    fly(const Offset(-1, 0.3), goal, _blue, const [
      (-0.3, 0.3, 0.13),
      (-0.54, 0.16, 0.09),
      (-0.6, 0.34, 0.08),
    ]);
    fly(const Offset(-1, 0.4), goal, _green, const [
      (-0.38, 0.56, 0.12),
      (-0.64, 0.52, 0.085),
      (-0.84, 0.6, 0.07),
    ]);
  }
}

/// The way through the campaign: beacons that burn again where it is won.
class CampaignChart extends StatelessWidget {
  const CampaignChart({super.key, required this.isOpen, required this.isWon});
  final bool Function(Mission) isOpen, isWon;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: AspectRatio(
      aspectRatio: 2.2,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _ChartPainter([
            for (final m in Mission.values)
              (isOpen: isOpen(m), isWon: isWon(m)),
          ], Theme.of(context).textTheme.bodyMedium?.fontFamily),
        ),
      ),
    ),
  );
}

class _ChartPainter extends _SpacePainter {
  const _ChartPainter(this.stages, this.font);
  final String? font;
  final List<({bool isOpen, bool isWon})> stages;

  static const _way = [
    Offset(0.09, 0.66),
    Offset(0.23, 0.36),
    Offset(0.39, 0.68),
    Offset(0.53, 0.34),
    Offset(0.66, 0.72),
    Offset(0.78, 0.38),
    Offset(0.92, 0.6),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    _sky(canvas, size, const [space, Color(0xFF14264A), Color(0xFF2A2146)]);
    _glow(canvas, Offset(w * 0.92, h * 0.5), h * 0.8, const [
      Color(0x50B5382E),
      Color(0x00B5382E),
    ]);
    _glow(canvas, Offset(w * 0.1, h * 0.6), h * 0.8, const [
      Color(0x404DA3FF),
      Color(0x004DA3FF),
    ]);
    _stars(canvas, size);
    final at = [for (final o in _way) Offset(o.dx * w, o.dy * h)];
    for (var i = 1; i < at.length; i++) {
      final isDone = stages[i - 1].isWon;
      final a = at[i - 1], b = at[i];
      final count = ((b - a).distance / (h * 0.045)).round();
      for (var k = 2; k < count - 1; k++) {
        canvas.drawCircle(
          Offset.lerp(a, b, k / count)!,
          h * 0.009,
          Paint()..color = isDone ? _gold : const Color(0x807C8596),
        );
      }
    }
    for (final (i, stage) in stages.indexed) {
      final r = h * 0.075;
      if (stage.isWon) {
        _glow(canvas, at[i], r * 3.2, [
          _flame.withValues(alpha: 0.7),
          _flame.withValues(alpha: 0),
        ]);
      }
      canvas
        ..drawCircle(
          at[i],
          r,
          Paint()
            ..color = stage.isWon
                ? _gold
                : stage.isOpen
                ? const Color(0xFF1F5FA8)
                : const Color(0xFF273047),
        )
        ..drawCircle(
          at[i],
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.2, h * 0.012)
            ..color = stage.isWon
                ? Colors.white
                : stage.isOpen
                ? const Color(0xFF9FD0FF)
                : const Color(0xFF59647A),
        );
      final text = TextPainter(
        text: TextSpan(
          text: '${i + 1}',
          style: TextStyle(
            fontFamily: font,
            fontSize: r * 1.15,
            fontWeight: FontWeight.w600,
            color: stage.isWon
                ? space
                : stage.isOpen
                ? Colors.white
                : const Color(0xFF9AA5B8),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, at[i] - text.size.center(Offset.zero));
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) => !listEquals(old.stages, stages);
}
