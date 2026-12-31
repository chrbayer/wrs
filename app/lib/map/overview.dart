import 'package:material_ui/material_ui.dart';
import 'package:wrs_core/wrs_core.dart';

import '../l10n/app_localizations.dart';
import '../theme.dart';
import 'camera.dart';

/// The whole map in a corner. A tap or drag moves the big one.
class Overview extends StatelessWidget {
  const Overview({super.key, required this.view, required this.camera});

  final PlayerView view;
  final MapCamera camera;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: camera,
    builder: (context, _) {
      final size = camera.overviewSize;
      if (size.isEmpty) return const SizedBox.shrink();
      void go(Offset at) => camera.moveTo(camera.fromOverview(at));
      return Semantics(
        label: AppLocalizations.of(context).overview,
        // At once, as a gesture would first wait for a long enough move.
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) => go(e.localPosition),
          onPointerMove: (e) => go(e.localPosition),
          child: CustomPaint(
            size: size,
            foregroundPainter: _FramePainter(camera),
            child: RepaintBoundary(
              child: CustomPaint(
                size: size,
                painter: _StarsPainter(view, camera),
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// Only what the player knows, just as on the big map.
class _StarsPainter extends CustomPainter {
  _StarsPainter(this.view, this.camera) : _map = camera.map;

  final PlayerView view;
  final MapCamera camera;

  /// Changes when the screen is turned.
  final Size _map;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..drawColor(const Color(0xFF05080F), BlendMode.src);
    if (view.config.fog && view.winner == null) {
      final sight = Paint()..color = const Color(0xFF1A2949);
      for (final s in view.ownStars) {
        canvas.drawCircle(
          camera.toOverview(camera.turn(s.x, s.y)),
          Rules.sight * camera.overviewScale,
          sight,
        );
      }
    }
    for (final s in view.stars.values) {
      final color = colorOf(s.owner);
      canvas.drawCircle(
        camera.toOverview(camera.turn(s.x, s.y)),
        s.owner == null ? 1.8 : 2.8,
        Paint()..color = s.inSight ? color : Color.lerp(color, space, 0.4)!,
      );
    }
    for (final b in view.blips) {
      canvas.drawRect(
        Rect.fromCircle(
          center: camera.toOverview(camera.turn(b.x, b.y)),
          radius: 1.8,
        ),
        Paint()..color = Color.lerp(colorOf(b.owner), Colors.white, 0.4)!,
      );
    }
  }

  @override
  bool shouldRepaint(_StarsPainter old) =>
      old.view != view || old.camera != camera || old._map != _map;
}

/// The border, and what the big map shows right now.
class _FramePainter extends CustomPainter {
  _FramePainter(this.camera) : super(repaint: camera);

  final MapCamera camera;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.stroke;
    canvas
      ..drawRect(
        Offset.zero & size,
        paint
          ..strokeWidth = 1.5
          ..color = const Color(0xFF5A6B8C),
      )
      ..drawRect(
        camera.overviewFrame.deflate(0.75),
        paint
          ..strokeWidth = 1.5
          ..color = const Color(0xFFFFC107),
      );
  }

  @override
  bool shouldRepaint(_FramePainter old) => old.camera != camera;
}
