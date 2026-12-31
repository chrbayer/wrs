import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:wrs_core/wrs_core.dart';

/// Which part of the map is on screen. On an upright screen the map is turned
/// over its diagonal, so it always uses the space well.
class MapCamera extends ChangeNotifier {
  static const _margin = 70.0;
  static const _maxScale = 2.5;

  /// A few stars alone would look lost if they were any larger.
  static const _maxFit = 1.3;

  Size _size = Size.zero;
  double _scale = 1;

  /// The place on the map in the middle of the screen, already turned.
  Offset _center = Offset.zero;
  bool _upright = false;

  /// Until the player moves the map, it follows the size of the screen.
  bool _showsAll = true;
  List<(int, int)> _framed = const [];

  double get scale => _scale;
  Size get size => _size;

  Size get _map => _upright
      ? Size(Rules.mapHeight.toDouble(), Rules.mapWidth.toDouble())
      : Size(Rules.mapWidth.toDouble(), Rules.mapHeight.toDouble());

  double get _minScale => math.min(
    _size.width / (_map.width + 2 * _margin),
    _size.height / (_map.height + 2 * _margin),
  );

  /// Called during layout, so it must not notify.
  void resize(Size size) {
    if (size == _size || size.isEmpty) return;
    final upright = size.height > size.width;
    if (upright != _upright) {
      _upright = upright;
      _center = Offset(_center.dy, _center.dx);
    }
    _size = size;
    if (_showsAll) {
      _fit();
    } else {
      _scale = _scale.clamp(_minScale, math.max(_minScale, _maxScale));
      _center = _within(_center);
    }
  }

  /// Shows all of the [stars] as large as possible.
  void frame(Iterable<StarView> stars) {
    _framed = [for (final s in stars) (s.x, s.y)];
    _fit();
    notifyListeners();
  }

  void _fit() {
    _showsAll = true;
    if (_size.isEmpty) return;
    if (_framed.isEmpty) {
      _scale = _minScale;
      _center = _map.center(Offset.zero);
      return;
    }
    var area = _turn(_framed.first.$1, _framed.first.$2) & Size.zero;
    for (final (x, y) in _framed) {
      area = area.expandToInclude(_turn(x, y) & Size.zero);
    }
    area = area.inflate(_margin);
    _scale = math
        .min(_size.width / area.width, _size.height / area.height)
        .clamp(_minScale, math.max(_minScale, _maxFit));
    _center = _within(area.center);
  }

  Offset _turn(num x, num y) => _upright
      ? Offset(y.toDouble(), x.toDouble())
      : Offset(x.toDouble(), y.toDouble());

  Offset toScreen(num x, num y) =>
      (_turn(x, y) - _center) * _scale + _size.center(Offset.zero);

  Offset _toMap(Offset screen) =>
      (screen - _size.center(Offset.zero)) / _scale + _center;

  Offset _within(Offset center) {
    double along(double c, double map, double screen) {
      final half = screen / 2 / _scale;
      final low = half - _margin, high = map + _margin - half;
      return low >= high ? map / 2 : c.clamp(low, high);
    }

    return Offset(
      along(center.dx, _map.width, _size.width),
      along(center.dy, _map.height, _size.height),
    );
  }

  void pan(Offset delta) {
    _showsAll = false;
    _center = _within(_center - delta / _scale);
    notifyListeners();
  }

  /// Zooms so that what is under [focal] stays there.
  void zoom(double factor, Offset focal) {
    final before = _toMap(focal);
    _scale = (_scale * factor).clamp(_minScale, math.max(_minScale, _maxScale));
    _showsAll = false;
    _center = _within(_center + before - _toMap(focal));
    notifyListeners();
  }

  /// Moves the map only if the place is not well visible.
  void show(num x, num y) {
    final inner = (Offset.zero & _size).deflate(
      math.min(60, _size.shortestSide / 4),
    );
    if (inner.contains(toScreen(x, y))) return;
    _showsAll = false;
    _center = _within(_turn(x, y));
    notifyListeners();
  }
}
