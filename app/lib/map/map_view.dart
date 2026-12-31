import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wrs_core/wrs_core.dart';

import 'camera.dart';
import 'map_painter.dart';

/// The map: drag to move, pinch or scroll to zoom, tap a star.
class MapView extends StatefulWidget {
  const MapView({
    super.key,
    required this.view,
    required this.camera,
    required this.selected,
    required this.target,
    required this.battles,
    required this.onTap,
    required this.onHold,
  });

  final PlayerView view;
  final MapCamera camera;
  final int? selected, target;
  final Set<int> battles;

  /// With the star, or null for empty space.
  final void Function(int? star) onTap;
  final void Function(int star) onHold;

  @override
  State<MapView> createState() => _MapViewState();
}

class _MapViewState extends State<MapView> {
  double _lastScale = 1;

  /// The closest star to a finger or mouse pointer.
  int? _starAt(Offset at) {
    int? best;
    var closest = double.infinity;
    for (final s in widget.view.stars.values) {
      final distance = (widget.camera.toScreen(s.x, s.y) - at).distance;
      final reach = math.max(28, starRadius(s.rate) * widget.camera.scale + 6);
      if (distance <= reach && distance < closest) {
        closest = distance;
        best = s.id;
      }
    }
    return best;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final camera = widget.camera..resize(constraints.biggest);
      return Listener(
        onPointerSignal: (signal) {
          if (signal is PointerScrollEvent) {
            camera.zoom(
              math.exp(-signal.scrollDelta.dy / 400),
              signal.localPosition,
            );
          }
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onScaleStart: (_) => _lastScale = 1,
          onScaleUpdate: (d) {
            camera.pan(d.focalPointDelta);
            if (d.scale != _lastScale) {
              camera.zoom(d.scale / _lastScale, d.localFocalPoint);
              _lastScale = d.scale;
            }
          },
          onTapUp: (d) => widget.onTap(_starAt(d.localPosition)),
          onLongPressStart: (d) {
            final star = _starAt(d.localPosition);
            if (star != null) widget.onHold(star);
          },
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size.infinite,
              painter: MapPainter(
                view: widget.view,
                camera: camera,
                selected: widget.selected,
                target: widget.target,
                battles: widget.battles,
              ),
            ),
          ),
        ),
      );
    },
  );
}
