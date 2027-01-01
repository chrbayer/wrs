import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wrs_core/wrs_core.dart';

import 'camera.dart';
import 'map_painter.dart';
import 'overview.dart';

/// How the map was clicked. A finger has only one way to do so.
enum MapButton { touch, left, right }

/// The map: drag to move, pinch or scroll to zoom, tap or click a star.
class MapView extends StatefulWidget {
  const MapView({
    super.key,
    required this.view,
    required this.camera,
    required this.selected,
    required this.target,
    required this.battles,
    this.goals = const {},
    required this.onTap,
    required this.onDoubleTap,
    required this.onHold,
    required this.onPointer,
    required this.hint,
  });

  final PlayerView view;
  final MapCamera camera;
  final int? selected, target;
  final Set<int> battles;

  /// Stars the player has to take in an exercise.
  final Set<int> goals;

  /// With the star, or null for empty space. Called at once, so the first tap
  /// of a double tap arrives here as well.
  final void Function(int? star, MapButton button) onTap;

  /// The second tap on the same place, instead of [onTap].
  final void Function(int? star, MapButton button) onDoubleTap;
  final void Function(int star) onHold;

  /// Whenever the player touches the map or moves the mouse over it.
  final void Function({required bool mouse}) onPointer;

  /// What to show beside a star under the mouse, or null.
  final Widget? Function(StarView star) hint;

  @override
  State<MapView> createState() => _MapViewState();
}

class _MapViewState extends State<MapView> {
  double _lastScale = 1;
  int? _hovered;

  /// The last tap, as long as a second one makes it a double tap.
  ({int? star, MapButton button, Offset at})? _first;
  Timer? _forget;

  @override
  void dispose() {
    _forget?.cancel();
    super.dispose();
  }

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

  void _tap(Offset at, MapButton button) {
    final star = _starAt(at);
    final first = _first;
    _forget?.cancel();
    if (first != null &&
        first.star == star &&
        first.button == button &&
        (at - first.at).distance < kDoubleTapSlop) {
      _first = null;
      widget.onDoubleTap(star, button);
      return;
    }
    _first = (star: star, button: button, at: at);
    _forget = Timer(kDoubleTapTimeout, () => _first = null);
    widget.onTap(star, button);
  }

  void _hover(int? star) {
    if (star != _hovered) setState(() => _hovered = star);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final camera = widget.camera..resize(constraints.biggest);
      return Stack(
        children: [
          Positioned.fill(child: _map(camera)),
          if (widget.view.stars[_hovered] case final star?)
            if (widget.hint(star) case final hint?)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomSingleChildLayout(
                    delegate: _Beside(camera, star),
                    child: hint,
                  ),
                ),
              ),
          Positioned(
            right: MapCamera.overviewGap,
            bottom: MapCamera.overviewGap,
            child: Overview(view: widget.view, camera: camera),
          ),
        ],
      );
    },
  );

  Widget _map(MapCamera camera) => MouseRegion(
    cursor: _hovered == null ? MouseCursor.defer : SystemMouseCursors.click,
    onHover: (e) {
      widget.onPointer(mouse: true);
      _hover(_starAt(e.localPosition));
    },
    onExit: (_) => _hover(null),
    child: Listener(
      onPointerDown: (e) =>
          widget.onPointer(mouse: e.kind == PointerDeviceKind.mouse),
      onPointerMove: (e) {
        if (e.kind == PointerDeviceKind.mouse &&
            e.buttons == kMiddleMouseButton) {
          camera.pan(e.localDelta);
        }
      },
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
        onTapUp: (d) => _tap(
          d.localPosition,
          d.kind == PointerDeviceKind.mouse ? MapButton.left : MapButton.touch,
        ),
        onSecondaryTapUp: (d) => _tap(d.localPosition, MapButton.right),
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
              goals: widget.goals,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Puts something next to a star, on the side with more room.
class _Beside extends SingleChildLayoutDelegate {
  _Beside(this.camera, this.star) : super(relayout: camera);

  final MapCamera camera;
  final StarView star;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(
        maxWidth: math.min(280, constraints.maxWidth),
        maxHeight: constraints.maxHeight,
      );

  @override
  Offset getPositionForChild(Size size, Size child) {
    final at = camera.toScreen(star.x, star.y);
    final away = starRadius(star.rate) * camera.scale + 24;
    final x = at.dx < size.width / 2
        ? at.dx + away
        : at.dx - away - child.width;
    return Offset(
      x.clamp(0, size.width - child.width),
      (at.dy - child.height / 2).clamp(0, size.height - child.height),
    );
  }

  @override
  bool shouldRelayout(_Beside old) => old.star != star || old.camera != camera;
}
