import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// A fighter of length [size] that flies towards [direction].
void paintFighter(
  Canvas canvas,
  Offset at,
  double size,
  double direction,
  Color color,
) {
  canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..rotate(direction)
    ..scale(size);
  canvas.drawPath(
    Path()
      ..moveTo(-0.4, -0.12)
      ..lineTo(-2.2, 0)
      ..lineTo(-0.4, 0.12)
      ..close(),
    Paint()
      ..shader = ui.Gradient.linear(
        const Offset(-0.4, 0),
        const Offset(-2.2, 0),
        [color.withValues(alpha: 0.8), color.withValues(alpha: 0)],
      ),
  );
  Path half(double side) => Path()
    ..moveTo(1, 0)
    ..lineTo(0.1, 0.17 * side)
    ..lineTo(-0.55, 0.62 * side)
    ..lineTo(-0.4, 0.16 * side)
    ..lineTo(-0.45, 0)
    ..close();
  canvas
    ..drawPath(half(-1), Paint()..color = Color.lerp(color, Colors.white, 0.5)!)
    ..drawPath(half(1), Paint()..color = Color.lerp(color, space, 0.35)!)
    ..drawCircle(const Offset(-0.42, 0), 0.11, Paint()..color = Colors.white)
    ..restore();
}

/// A bomber: broad and heavy, with two engines.
void paintBomber(
  Canvas canvas,
  Offset at,
  double size,
  double direction,
  Color color,
) {
  canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..rotate(direction)
    ..scale(size);
  for (final y in const [-0.24, 0.24]) {
    canvas.drawPath(
      Path()
        ..moveTo(-0.6, y - 0.1)
        ..lineTo(-1.7, y)
        ..lineTo(-0.6, y + 0.1)
        ..close(),
      Paint()
        ..shader = ui.Gradient.linear(Offset(-0.6, y), Offset(-1.7, y), [
          color.withValues(alpha: 0.8),
          color.withValues(alpha: 0),
        ]),
    );
  }
  Path half(double side) => Path()
    ..moveTo(0.9, 0)
    ..lineTo(0.75, 0.2 * side)
    ..lineTo(0.2, 0.3 * side)
    ..lineTo(-0.15, 0.85 * side)
    ..lineTo(-0.5, 0.85 * side)
    ..lineTo(-0.45, 0.35 * side)
    ..lineTo(-0.7, 0.3 * side)
    ..lineTo(-0.7, 0)
    ..close();
  canvas
    ..drawPath(half(-1), Paint()..color = Color.lerp(color, Colors.white, 0.5)!)
    ..drawPath(half(1), Paint()..color = Color.lerp(color, space, 0.35)!);
  // What it carries.
  for (final x in const [-0.3, 0.0, 0.3]) {
    canvas.drawCircle(
      Offset(x, 0),
      0.08,
      Paint()..color = const Color(0xFFFFD54F),
    );
  }
  for (final y in const [-0.24, 0.24]) {
    canvas.drawCircle(Offset(-0.66, y), 0.1, Paint()..color = Colors.white);
  }
  canvas.restore();
}

/// One ship that flies to the right, as large as there is room.
class ShipPicture extends StatelessWidget {
  const ShipPicture({super.key, required this.bomber});
  final bool bomber;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _One(bomber));
}

class _One extends CustomPainter {
  const _One(this.bomber);
  final bool bomber;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = math.min(size.width / 3.4, size.height / 1.9);
    final at = Offset(size.width / 2 + unit * 0.5, size.height / 2);
    (bomber ? paintBomber : paintFighter)(canvas, at, unit, 0, colorOf(0));
  }

  @override
  bool shouldRepaint(_One old) => old.bomber != bomber;
}
