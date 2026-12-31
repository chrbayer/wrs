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
      var clocks = 0, fleets = 0, crowded = 0;
      for (var seed = 1; seed <= 12; seed++) {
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
        ).placeLabels();
        Iterable<MapLabel> of(LabelKind kind) =>
            labels.where((l) => l.kind == kind);
        expect(of(LabelKind.ships), hasLength(view.stars.length));
        expect(of(LabelKind.chosenName), hasLength(1));
        expect(of(LabelKind.fleet), hasLength(view.fleets.length));
        for (final (i, a) in labels.indexed) {
          if (a.crowded) {
            // Only a fleet may ever be without a free place.
            expect(a.kind, LabelKind.fleet);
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
      // On a small screen most ways are too short for it.
      if (size.width > 900) expect(clocks, greaterThan(fleets ~/ 2));
    }
  });
}
