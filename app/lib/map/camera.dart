import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:wrs_core/wrs_core.dart';

/// Which part of the map is on screen. On an upright screen the map is turned
/// over its diagonal, so it always uses the space well.
class MapCamera extends ChangeNotifier {
  /// Around the map, with room for the texts at the outermost stars.
  static const _margin = 110.0;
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

  /// The [scale] that shows the whole map.
  double get wholeScale => _minScale;

  /// Room between the overview and the edge of the screen.
  static const overviewGap = 8.0;

  bool _overview = true;

  /// Whether the player wants the small map in the corner.
  bool get overview => _overview;
  set overview(bool on) {
    _overview = on;
    if (_showsAll) {
      _fit();
    } else {
      _center = _within(_center);
    }
    notifyListeners();
  }

  /// Zero if it is not wanted or the whole map is on screen anyway.
  Size get overviewSize {
    if (!_overview ||
        _size.isEmpty ||
        (_size.width >= map.width * _scale &&
            _size.height >= map.height * _scale)) {
      return Size.zero;
    }
    // Along its longer side the map may take more of the screen.
    final most = _upright
        ? Size(_size.width * 0.3, math.min(_size.height * 0.45, 260))
        : Size(math.min(_size.width * 0.36, 260), _size.height * 0.3);
    final all = _reach.size;
    return all * math.min(most.width / all.width, most.height / all.height);
  }

  /// What the overview shows: the map and the space around it that can be
  /// brought on screen as well.
  Rect get _reach => (Offset.zero & map).inflate(_margin);

  /// How large the overview draws what is one unit long on the map.
  double get overviewScale => overviewSize.width / _reach.width;

  /// Where a place, already turned, is on the overview.
  Offset toOverview(Offset place) => (place - _reach.topLeft) * overviewScale;

  /// The reverse of [toOverview].
  Offset fromOverview(Offset at) => at / overviewScale + _reach.topLeft;

  /// What is on screen, as it lies on the overview. Its size depends only on
  /// the zoom: where the map can be moved even further to get stars out from
  /// under the overview, it stays at the edge.
  Rect get overviewFrame {
    final all = overviewSize, part = visible.size * overviewScale;
    final size = Size(
      math.min(part.width, all.width),
      math.min(part.height, all.height),
    );
    final at = toOverview(visible.center) - size.center(Offset.zero);
    return Offset(
          at.dx.clamp(0, all.width - size.width),
          at.dy.clamp(0, all.height - size.height),
        ) &
        size;
  }

  /// How much further the map can be moved, so that every star can be brought
  /// out from under the overview: to the side or up, whichever takes less.
  Offset get _covered {
    final size = overviewSize;
    if (size.isEmpty) return Offset.zero;
    return _upright
        ? Offset(size.width + overviewGap, 0)
        : Offset(0, size.height + overviewGap);
  }

  /// The part of the map on screen, possibly beyond its edges.
  Rect get visible => Rect.fromCenter(
    center: _center,
    width: _size.width / _scale,
    height: _size.height / _scale,
  );
  Size get size => _size;

  /// The size of the map, as [turn] turns it.
  Size get map => _upright
      ? Size(Rules.mapHeight.toDouble(), Rules.mapWidth.toDouble())
      : Size(Rules.mapWidth.toDouble(), Rules.mapHeight.toDouble());

  double get _minScale => math.min(
    _size.width / (map.width + 2 * _margin),
    _size.height / (map.height + 2 * _margin),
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

  /// Shows the whole map, with all that is still unknown.
  void showMap() => frame(const []);

  void _fit() {
    _showsAll = true;
    if (_size.isEmpty) return;
    if (_framed.isEmpty) {
      _scale = _minScale;
      _center = map.center(Offset.zero);
      return;
    }
    var area = turn(_framed.first.$1, _framed.first.$2) & Size.zero;
    for (final (x, y) in _framed) {
      area = area.expandToInclude(turn(x, y) & Size.zero);
    }
    area = area.inflate(_margin);
    void into(Size room) {
      _scale = math
          .min(room.width / area.width, room.height / area.height)
          .clamp(_minScale, math.max(_minScale, _maxFit));
      _center = _within(
        area.center +
            Offset(_size.width - room.width, _size.height - room.height) /
                2 /
                _scale,
      );
    }

    into(_size);
    final small = overviewSize;
    final corner = Rect.fromLTRB(
      _size.width - small.width - overviewGap,
      _size.height - small.height - overviewGap,
      _size.width,
      _size.height,
    ).inflate(20);
    if (!small.isEmpty &&
        _framed.any((s) => corner.contains(toScreen(s.$1, s.$2)))) {
      final covered = _covered;
      into(Size(_size.width - covered.dx, _size.height - covered.dy));
    }
  }

  /// A place on the map as it lies on this screen.
  Offset turn(num x, num y) => _upright
      ? Offset(y.toDouble(), x.toDouble())
      : Offset(x.toDouble(), y.toDouble());

  /// The place on the map in the middle of the screen, not turned.
  Offset get middle => turn(_center.dx, _center.dy);

  Offset toScreen(num x, num y) => toSheet(x, y) + sheet;

  /// A place on the map as large as on screen, but not moved: this changes
  /// only with the zoom.
  Offset toSheet(num x, num y) => turn(x, y) * _scale;

  /// Where the corner of the map is on the screen.
  Offset get sheet => _size.center(Offset.zero) - _center * _scale;

  Offset _toMap(Offset screen) =>
      (screen - _size.center(Offset.zero)) / _scale + _center;

  Offset _within(Offset center) {
    double along(double c, double map, double screen, double covered) {
      final half = screen / 2 / _scale;
      final low = half - _margin;
      final high = map + _margin + covered / _scale - half;
      if (low < high) return c.clamp(low, high);
      return covered == 0 ? map / 2 : (map / 2).clamp(high, low);
    }

    final covered = _covered;
    return Offset(
      along(center.dx, map.width, _size.width, covered.dx),
      along(center.dy, map.height, _size.height, covered.dy),
    );
  }

  void pan(Offset delta) {
    _showsAll = false;
    _center = _within(_center - delta / _scale);
    notifyListeners();
  }

  /// Brings a place, already turned, to the middle of the screen.
  void moveTo(Offset place) {
    _showsAll = false;
    _center = _within(place);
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
    _center = _within(turn(x, y));
    notifyListeners();
  }
}
