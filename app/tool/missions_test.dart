import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wrs_app/session/campaign.dart';
import 'package:wrs_core/wrs_core.dart';

import '../test/mission_player.dart';

/// Not a test: measures how often simple ways to play win each mission.
///
///     N=150 flutter test tool/missions_test.dart
void main() {
  final n = int.parse(Platform.environment['N'] ?? '60');
  for (final m in Mission.values) {
    test(m.name, () {
      for (final h in Hardness.values) {
        for (final way in Way.values) {
          if (way == Way.joining && m != Mission.oriel) continue;
          var won = 0;
          final rounds = <int>[], lost = <int>[];
          final bonus = List.filled(m.bonuses.length, 0);
          for (var seed = 1; seed <= n; seed++) {
            final r = playMission(m, h, seed * 77, way);
            if (!r.isWon) continue;
            final v = viewFor(r.state, 0);
            won++;
            rounds.add(v.round - 1);
            lost.add(v.deeds.shipsLost);
            for (final (i, b) in m.bonuses.indexed) {
              if (b.isDone(v)) bonus[i]++;
            }
          }
          rounds.sort();
          lost.sort();
          // Quarter, half and three quarters of them.
          String mid(List<int> l) => l.isEmpty
              ? '-'
              : '${l[l.length ~/ 4]}/${l[l.length ~/ 2]}/${l[l.length * 3 ~/ 4]}';
          stdout.writeln(
            '${m.name} ${h.name} ${way.name} won ${won * 100 ~/ n}% rounds ${mid(rounds)} ships lost ${mid(lost)} extra goals ${bonus.map((b) => won == 0 ? 0 : b * 100 ~/ won).join("/")}%',
          );
        }
      }
    });
  }
}
