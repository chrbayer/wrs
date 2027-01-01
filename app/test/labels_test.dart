import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wrs_app/map/camera.dart';
import 'package:wrs_app/map/labels.dart';
import 'package:wrs_app/map/map_painter.dart';

import 'helpers.dart';

void main() {
  setUpAll(loadFonts);

  testWidgets('labels stay readable with many fleets', (tester) async {
    for (final size in [const Size(400, 420), const Size(940, 630)]) {
      var clocks = 0, fleets = 0, crowded = 0, blips = 0;
      for (var seed = 1; seed <= 30; seed++) {
        final session = busySession(seed);
        final view = session.view;
        // Lost already.
        if (view.ownStars.isEmpty) continue;
        final camera = MapCamera()
          ..resize(size)
          ..frame(view.stars.values);
        final own = view.ownStars.first.id;
        final labels = MapPainter(
          view: view,
          camera: camera,
          selected: own,
          target: null,
          battles: const {},
          goals: const {},
        ).placeLabels();
        Iterable<MapLabel> of(LabelKind kind) =>
            labels.where((l) => l.kind == kind);
        expect(of(LabelKind.ships), hasLength(view.stars.length));
        expect(of(LabelKind.chosenName), hasLength(1));
        expect(of(LabelKind.fleet), hasLength(view.fleets.length));
        expect(
          of(LabelKind.blip),
          hasLength(lessThanOrEqualTo(view.blips.length)),
        );
        blips += of(LabelKind.blip).length;
        for (final (i, a) in labels.indexed) {
          if (a.crowded) {
            // The number of ships always has a free place.
            expect(a.kind, isNot(LabelKind.ships));
            crowded++;
          }
          for (final b in labels.skip(i + 1)) {
            if (a.crowded || b.crowded) continue;
            expect(a.area.overlaps(b.area), isFalse);
          }
        }
        fleets += view.fleets.length;
        clocks += labels.where((l) => l.clock).length;
        for (final l in labels) {
          l.dispose();
        }
        camera.dispose();
        session.dispose();
      }
      expect(crowded, lessThanOrEqualTo(size.width > 900 ? 0 : fleets ~/ 25));
      expect(fleets, greaterThan(60));
      expect(blips, greaterThan(0));
      // On a small screen most ways are too short for it.
      if (size.width > 900) expect(clocks, greaterThan(fleets ~/ 2));
    }
  });

  testWidgets('labels do not jump while the map is moved', (tester) async {
    for (var seed = 1; seed <= 30; seed++) {
      final session = busySession(seed);
      final view = session.view;
      for (final zoom in [1.0, 1.17, 1.4, 1.73, 2.1]) {
        final camera = MapCamera()
          ..resize(const Size(940, 630))
          ..frame(view.stars.values)
          ..zoom(zoom, Offset.zero);
        List<Rect> places() {
          final labels = MapPainter(
            view: view,
            camera: camera,
            selected: null,
            target: null,
            battles: const {},
            goals: const {},
          ).placeLabels();
          for (final l in labels) {
            l.dispose();
          }
          return [for (final l in labels) l.area];
        }

        final before = places();
        var moved = false;
        for (var i = 0; i < 24; i++) {
          final sheet = camera.sheet;
          camera.pan(Offset(i < 12 ? 7.37 : -6.91, i.isEven ? 3.3 : -2.71));
          moved |= camera.sheet != sheet;
          expect(places(), before);
        }
        // Where everything fits, there is nothing to move.
        if (zoom > 1.5) expect(moved, isTrue);
        camera.dispose();
      }
      session.dispose();
    }
  });
}
