import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:turn_frame_app/turn_frame_app.dart';

import '../l10n/app_localizations.dart';
import '../session/campaign.dart';
import '../session/training.dart';
import '../theme.dart';
import '../version.dart';
import 'ships.dart';

part 'exercise_scenery.dart';
part 'mission_scenery.dart';

/// The name of the game above a sun and its planet.
class GameBanner extends StatelessWidget {
  const GameBanner({super.key, this.leading, this.action});
  final Widget? leading, action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TitleBanner(
      title: AppLocalizations.of(context).appTitle,
      style: theme.textTheme.displaySmall?.copyWith(
        color: Colors.white,
        fontWeight: FontWeight.w500,
        letterSpacing: 5,
        shadows: const [
          Shadow(blurRadius: 18, color: Color(0xFF4DA3FF)),
          Shadow(blurRadius: 4, color: space),
        ],
      ),
      // The picture fades into the page there.
      color: Theme.of(context).colorScheme.onSurface,
      version: appVersion,
      leading: leading,
      action: action,
      picture: ClipRect(
        child: CustomPaint(painter: _SceneryPainter(theme.colorScheme.surface)),
      ),
    );
  }
}

/// How a game has ended, for any size.
class EndPicture extends StatelessWidget {
  const EndPicture({
    super.key,
    required this.won,
    required this.winner,
    required this.loser,
  });

  final bool won;
  final Color winner, loser;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: CustomPaint(
      size: Size.infinite,
      painter: _SceneryPainter(
        Theme.of(context).colorScheme.surface,
        end: (won: won, winner: winner, loser: loser),
      ),
    ),
  );
}

typedef _End = ({bool won, Color winner, Color loser});

class _SceneryPainter extends _SpacePainter {
  const _SceneryPainter(this.ground, {this.end});

  /// Null for the title.
  final _End? end;

  /// The color below the picture, into which it fades.
  final Color ground;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    // Everything keeps its size on very wide windows.
    final unit = math.min(w, h * 1.5);
    final middle = Offset(w / 2, h);
    if (end case final end?) {
      (end.won ? _victory : _defeat)(canvas, size, unit, end);
      return;
    }
    final sun = middle + Offset(-unit * 0.3, -h * 0.42);
    final planet = middle + Offset(unit * 0.25, -h * 0.13);

    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, h),
          const [space, Color(0xFF101A38), Color(0xFF241B3D)],
          const [0, 0.6, 1],
        ),
    );
    _glow(canvas, Offset(w * 0.78, h * 0.3), unit * 0.6, const [
      Color(0x3D5B3FA8),
      Color(0x005B3FA8),
    ]);
    _glow(canvas, Offset(w * 0.12, h * 0.75), unit * 0.65, const [
      Color(0x40C2553D),
      Color(0x00C2553D),
    ]);
    _stars(canvas, size);
    _sun(canvas, sun, unit);
    _planet(canvas, planet, unit * 0.19, sun);
    _battle(canvas, middle, h, unit);

    canvas.drawRect(
      Rect.fromLTRB(0, h * 0.82, w, h),
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, h * 0.82), Offset(0, h), [
          ground.withValues(alpha: 0),
          ground,
        ]),
    );
  }

  /// The own fleet comes home at sunrise.
  void _victory(Canvas canvas, Size size, double unit, _End end) {
    final w = size.width, h = size.height;
    final planet = Offset(w / 2, h * 0.98), radius = unit * 0.42;
    final sun = Offset(w / 2, h * 0.98 - radius * 1.02);
    _sky(canvas, size, const [space, Color(0xFF17305E), Color(0xFF8A4B2E)]);
    _stars(canvas, size);
    // Rays from behind the planet.
    for (var i = 0; i < 9; i++) {
      final angle = -math.pi * (0.1 + 0.1 * i);
      final far = math.max(w, h) * 1.3;
      canvas.drawPath(
        Path()..addPolygon([
          sun,
          sun + Offset.fromDirection(angle - 0.05, far),
          sun + Offset.fromDirection(angle + 0.05, far),
        ], true),
        Paint()
          ..shader = ui.Gradient.radial(sun, unit * 0.9, const [
            Color(0x59FFD98A),
            Color(0x00FFD98A),
          ]),
      );
    }
    _sun(canvas, sun, unit * 1.3);
    _planet(canvas, planet, radius, sun + Offset(0, -h));
    // Fires of joy, each in its own color.
    for (final (i, (x, y, r)) in const [
      (-0.4, 0.24, 0.1),
      (0.4, 0.2, 0.11),
      (-0.24, 0.1, 0.07),
      (0.24, 0.34, 0.06),
    ].indexed) {
      final color = i.isEven ? end.winner : const Color(0xFFFFD54F);
      final at = Offset(w / 2 + x * unit, h * y);
      _glow(canvas, at, r * unit, [
        color.withValues(alpha: 0.45),
        color.withValues(alpha: 0),
      ]);
      for (var k = 0; k < 16; k++) {
        final way = Offset.fromDirection(k * math.pi / 8, r * unit);
        canvas
          ..drawLine(
            at + way * 0.35,
            at + way * 0.85,
            Paint()
              ..color = color.withValues(alpha: 0.7)
              ..strokeCap = StrokeCap.round
              ..strokeWidth = math.max(1, unit * 0.004),
          )
          ..drawCircle(
            at + way,
            math.max(1, unit * 0.006),
            Paint()..color = Color.lerp(color, Colors.white, 0.5)!,
          );
      }
    }
    for (final (x, y, big, bomber) in const [
      (0.0, 0.2, 0.085, false),
      (-0.13, 0.3, 0.06, false),
      (0.13, 0.3, 0.06, false),
      (-0.26, 0.41, 0.06, true),
      (0.26, 0.41, 0.06, true),
    ]) {
      (bomber ? paintBomber : paintFighter)(
        canvas,
        Offset(w / 2 + x * unit, h * y),
        big * unit,
        -math.pi / 2,
        end.winner,
      );
    }
  }

  /// Wrecks above a world that burns, and others who watch over it.
  void _defeat(Canvas canvas, Size size, double unit, _End end) {
    final w = size.width, h = size.height;
    final planet = Offset(w / 2 - unit * 0.12, h * 0.95), radius = unit * 0.4;
    _sky(canvas, size, const [space, Color(0xFF1B1526), Color(0xFF3A1518)]);
    _stars(canvas, size);
    _glow(canvas, Offset(w * 0.8, h * 0.2), unit * 0.7, [
      end.winner.withValues(alpha: 0.22),
      end.winner.withValues(alpha: 0),
    ]);
    final disc = Path()
      ..addOval(Rect.fromCircle(center: planet, radius: radius));
    _glow(canvas, planet, radius * 1.25, const [
      Color(0x99FF5A2F),
      Color(0x00FF5A2F),
    ]);
    canvas
      ..save()
      ..clipPath(disc)
      ..drawPaint(Paint()..color = const Color(0xFF241A22));
    final random = math.Random(8);
    for (var i = 0; i < 9; i++) {
      var at =
          planet +
          Offset((random.nextDouble() - 0.5) * 1.7, -random.nextDouble()) *
              radius;
      final crack = Path()..moveTo(at.dx, at.dy);
      for (var k = 0; k < 5; k++) {
        at +=
            Offset(random.nextDouble() - 0.5, random.nextDouble() - 0.35) *
            radius *
            0.3;
        crack.lineTo(at.dx, at.dy);
      }
      for (final (width, color) in const [
        (0.03, Color(0x66FF5A2F)),
        (0.008, Color(0xFFFFB35C)),
      ]) {
        canvas.drawPath(
          crack,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = radius * width
            ..color = color,
        );
      }
    }
    canvas.restore();
    for (final (x, y, r) in const [
      (-0.1, 0.0, 0.16),
      (0.16, 0.12, 0.11),
      (-0.3, 0.1, 0.1),
    ]) {
      _glow(
        canvas,
        planet + Offset(x * unit, -radius * (0.9 - y)),
        r * unit,
        const [Color(0xCCFFD08A), Color(0x80FF6A2F), Color(0x00FF5A2F)],
      );
    }
    // What is left of the own fleet, drifting without engines.
    for (var i = 0; i < 26; i++) {
      final at = Offset(
        w / 2 + (random.nextDouble() - 0.5) * unit,
        h * (0.3 + 0.3 * random.nextDouble()),
      );
      final part = unit * (0.006 + 0.018 * random.nextDouble());
      canvas.drawPath(
        Path()..addPolygon([
          for (var k = 0; k < 3; k++)
            at +
                Offset.fromDirection(
                  2 * math.pi * (k / 3 + random.nextDouble() * 0.25),
                  part,
                ),
        ], true),
        Paint()
          ..color = Color.lerp(
            end.loser,
            space,
            0.25 + 0.5 * random.nextDouble(),
          )!,
      );
    }
    for (final (x, y, big, bomber) in const [
      (0.28, 0.13, 0.07, true),
      (0.1, 0.09, 0.05, false),
      (0.44, 0.1, 0.045, false),
      (0.3, 0.27, 0.045, false),
    ]) {
      (bomber ? paintBomber : paintFighter)(
        canvas,
        Offset(w / 2 + x * unit, h * y),
        big * unit,
        math.pi * 0.8,
        end.winner,
      );
    }
  }

  void _battle(Canvas canvas, Offset middle, double h, double unit) {
    Offset at(double x, double y) => middle + Offset(x * unit, -y * h);
    final blue = [
      (at(0.1, 0.5), 0.055),
      (at(0.23, 0.58), 0.04),
      (at(0.2, 0.42), 0.04),
      (at(0.34, 0.5), 0.03),
      (at(0.35, 0.63), 0.026),
    ];
    final red = [
      (at(-0.13, 0.24), 0.05),
      (at(-0.26, 0.19), 0.038),
      (at(-0.22, 0.32), 0.034),
      (at(-0.38, 0.25), 0.028),
    ];
    final down = (red.first.$1 - blue.first.$1).direction;
    for (final (from, to, color) in [
      (blue.first.$1, red.first.$1, const Color(0xFF8CC6FF)),
      (red[2].$1, blue[2].$1, const Color(0xFFFF9A85)),
    ]) {
      _shot(canvas, from, to, color, unit);
    }
    _glow(canvas, red.first.$1, unit * 0.06, const [
      Color(0xCCFFE0A0),
      Color(0x00FF7A2F),
    ]);
    for (final (place, size) in blue) {
      paintFighter(canvas, place, size * unit, down, colorOf(0));
    }
    for (final (place, size) in red) {
      paintFighter(canvas, place, size * unit, down + math.pi, colorOf(1));
    }
  }

  @override
  bool shouldRepaint(_SceneryPainter old) =>
      old.ground != ground || old.end != end;
}

/// What all pictures of space are made of.
abstract class _SpacePainter extends CustomPainter {
  const _SpacePainter();

  void _sky(Canvas canvas, Size size, List<Color> colors) => canvas.drawRect(
    Offset.zero & size,
    Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(0, size.height),
        colors,
        const [0, 0.55, 1],
      ),
  );

  void _glow(Canvas canvas, Offset at, double radius, List<Color> colors) =>
      canvas.drawCircle(
        at,
        radius,
        Paint()
          ..shader = ui.Gradient.radial(at, radius, colors, [
            for (var i = 0; i < colors.length; i++) i / (colors.length - 1),
          ]),
      );

  void _stars(Canvas canvas, Size size) {
    final random = math.Random(4);
    final count = (size.width * size.height / 900).clamp(80, 600).toInt();
    for (var i = 0; i < count; i++) {
      final bright = math.pow(random.nextDouble(), 4).toDouble();
      canvas.drawCircle(
        Offset(
          random.nextDouble() * size.width,
          random.nextDouble() * size.height,
        ),
        0.5 + 1.1 * bright,
        Paint()
          ..color = Color.lerp(
            const Color(0xFFAFC8FF),
            const Color(0xFFFFE9C9),
            random.nextDouble(),
          )!.withValues(alpha: 0.3 + 0.7 * bright),
      );
    }
  }

  void _sun(Canvas canvas, Offset at, double unit) {
    _glow(canvas, at, unit * 0.42, const [
      Color(0x80FFB347),
      Color(0x00FF7A2F),
    ]);
    _glow(canvas, at, unit * 0.17, const [
      Color(0xE6FFD98A),
      Color(0x00FFB347),
    ]);
    final radius = unit * 0.068;
    canvas.drawCircle(
      at,
      radius,
      Paint()
        ..shader = ui.Gradient.radial(
          at,
          radius,
          const [Color(0xFFFFFFF2), Color(0xFFFFEDB0), Color(0xFFFFC85C)],
          const [0, 0.65, 1],
        ),
    );
  }

  void _planet(
    Canvas canvas,
    Offset at,
    double radius,
    Offset sun, {
    Color color = const Color(0xFF2F6FB5),
    bool hasRing = true,
  }) {
    final away = (at - sun) / (at - sun).distance;
    _glow(canvas, at, radius * 1.3, [
      Color.lerp(color, Colors.white, 0.25)!.withValues(alpha: 0.6),
      Color.lerp(color, Colors.white, 0.25)!.withValues(alpha: 0),
    ]);
    final disc = Path()..addOval(Rect.fromCircle(center: at, radius: radius));
    if (hasRing) _ring(canvas, at, radius, behind: true);
    canvas
      ..save()
      ..clipPath(disc)
      ..drawPaint(Paint()..color = color)
      ..translate(at.dx, at.dy)
      ..rotate(-0.3);
    // Bands of clouds.
    final random = math.Random(11);
    for (var y = -1.0; y < 1; y += 0.13) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset((random.nextDouble() - 0.5) * radius, y * radius),
          width: radius * (1.4 + 1.4 * random.nextDouble()),
          height: radius * (0.05 + 0.09 * random.nextDouble()),
        ),
        Paint()
          ..color =
              (random.nextBool()
                      ? Color.lerp(color, Colors.white, 0.55)!
                      : Color.lerp(color, Colors.black, 0.35)!)
                  .withValues(alpha: 0.35)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius * 0.025),
      );
    }
    canvas
      ..restore()
      // The side away from the sun lies in the dark.
      ..drawPath(
        disc,
        Paint()
          ..shader = ui.Gradient.radial(
            at - away * radius * 0.75,
            radius * 1.75,
            const [Color(0x40FFE2B0), Color(0x00000000), Color(0xF2050913)],
            const [0, 0.35, 0.95],
          ),
      );
    if (hasRing) _ring(canvas, at, radius, behind: false);
  }

  void _ring(Canvas canvas, Offset at, double radius, {required bool behind}) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(-0.3);
    for (final (size, width, color) in const [
      (1.42, 0.05, Color(0x80BFD4EE)),
      (1.56, 0.09, Color(0x66D9C7A8)),
      (1.72, 0.03, Color(0x50BFD4EE)),
    ]) {
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset.zero,
          width: 2 * radius * size,
          height: 2 * radius * size * 0.2,
        ),
        behind ? math.pi : 0,
        math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = radius * width
          ..color = color,
      );
    }
    canvas.restore();
  }

  void _shot(Canvas canvas, Offset from, Offset to, Color color, double unit) {
    final start = Offset.lerp(from, to, 0.2)!,
        end = Offset.lerp(from, to, 0.9)!;
    for (final (width, paint) in [
      (0.012, color.withValues(alpha: 0.3)),
      (0.004, color),
    ]) {
      canvas.drawLine(
        start,
        end,
        Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = math.max(1, unit * width)
          ..color = paint,
      );
    }
  }
}
