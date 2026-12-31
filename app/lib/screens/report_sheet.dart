import 'package:material_ui/material_ui.dart';
import 'package:wrs_core/wrs_core.dart';

import '../l10n/app_localizations.dart';
import '../texts.dart';
import '../theme.dart';

/// What happened in the last round. A tap on an entry returns its star.
class ReportSheet extends StatelessWidget {
  const ReportSheet({super.key, required this.view, required this.events});

  final PlayerView view;
  final List<GameEvent> events;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final me = view.player;
    String name(int star) => view.stars[star]?.name ?? '?';
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: 12),
        children: [
          ListTile(
            title: Text(
              '${l.report} · ${l.roundN(view.round - 1)}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            trailing: IconButton(
              tooltip: l.close,
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close),
            ),
          ),
          if (events.isEmpty) ListTile(title: Text(l.nothingHappened)),
          for (final event in events)
            switch (event) {
              Battle(:final star, :final stages, :final holder) => ListTile(
                leading: Icon(Icons.flash_on, color: colorOf(holder)),
                title: Text(l.battleAt(name(star))),
                subtitle: Text(
                  [
                    for (final s in stages) ...[
                      l.stage(
                        l.player(s.attacker, me),
                        s.attackers.total,
                        l.player(s.defender, me),
                        s.defenders.total,
                      ),
                      l.stageResult(s, me),
                    ],
                  ].join('\n'),
                ),
                onTap: () => Navigator.pop(context, star),
              ),
              Upgraded(:final star, :final rate) => ListTile(
                leading: const Icon(Icons.trending_up),
                title: Text(l.upgradedTo(name(star), rate)),
                onTap: () => Navigator.pop(context, star),
              ),
              PlayerOut(:final player) => ListTile(
                leading: Icon(Icons.flag, color: colorOf(player)),
                title: Text(
                  player == me ? l.youOut : l.playerOut(l.player(player, me)),
                ),
              ),
            },
        ],
      ),
    );
  }
}
