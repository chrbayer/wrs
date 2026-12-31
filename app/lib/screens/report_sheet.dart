import 'package:material_ui/material_ui.dart';
import 'package:wrs_core/wrs_core.dart';

import '../l10n/app_localizations.dart';
import '../session/game_session.dart';
import '../texts.dart';
import '../theme.dart';

/// What happened in the last round. A tap on an entry returns its star.
class ReportSheet extends StatelessWidget {
  const ReportSheet({
    super.key,
    required this.view,
    required this.players,
    required this.events,
  });

  final PlayerView view;
  final Players players;
  final List<GameEvent> events;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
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
              Battle(
                :final star,
                :final stages,
                :final holder,
                :final rateLost,
              ) =>
                ListTile(
                  leading: Icon(Icons.flash_on, color: colorOf(holder)),
                  title: Text(l.battleAt(name(star))),
                  subtitle: Text(
                    [
                      for (final s in stages) ...[
                        l.stage(
                          [
                            l.player(s.attacker, players),
                            if (s.helper case final helper?)
                              l.player(helper, players),
                          ].join(' + '),
                          l.forceText(s.attackers),
                          l.player(s.defender, players),
                          l.forceText(s.defenders),
                        ),
                        if (!s.shotDown.isEmpty)
                          l.shotDown(l.forceText(s.shotDown)),
                        if (s.batteriesLost > 0)
                          l.batteriesLost(l.batteriesN(s.batteriesLost)),
                        if (s.morale < 100) l.tired(s.morale),
                        l.stageResult(s, players),
                      ],
                      if (rateLost > 0) l.rateLost(rateLost),
                    ].join('\n'),
                  ),
                  onTap: () => Navigator.pop(context, star),
                ),
              Upgraded(:final star, :final rate) => ListTile(
                leading: const Icon(Icons.trending_up),
                title: Text(l.upgradedTo(name(star), rate)),
                onTap: () => Navigator.pop(context, star),
              ),
              Fortified(:final star, :final batteries) => ListTile(
                leading: const Icon(Icons.shield_outlined),
                title: Text(l.fortifiedTo(name(star), l.batteriesN(batteries))),
                onTap: () => Navigator.pop(context, star),
              ),
              Uprising(
                :final star,
                :final rebels,
                :final garrison,
                :final left,
                :final free,
              ) =>
                ListTile(
                  leading: const Icon(Icons.campaign, color: warning),
                  title: Text(l.uprisingAt(name(star))),
                  subtitle: Text(
                    [
                      l.uprisingForces(
                        l.forceText(rebels),
                        l.forceText(garrison),
                      ),
                      if (free)
                        l.uprisingLost(l.forceText(left))
                      else
                        l.youHold(l.forceText(left)),
                    ].join('\n'),
                  ),
                  onTap: () => Navigator.pop(context, star),
                ),
              PactNews(:final change, :final player, :final round) => ListTile(
                leading: Icon(Icons.handshake, color: colorOf(player)),
                title: Text(
                  l.pactNews(change, l.player(player, players), round),
                ),
              ),
              Gift(:final star, :final from, :final force) => ListTile(
                leading: Icon(Icons.card_giftcard, color: colorOf(from)),
                title: Text(
                  l.giftFrom(
                    l.player(from, players),
                    l.forceText(force),
                    name(star),
                  ),
                ),
                onTap: () => Navigator.pop(context, star),
              ),
              TurnedBack(:final star, :final force) => ListTile(
                leading: const Icon(Icons.u_turn_left),
                title: Text(l.turnedBack(l.forceText(force), name(star))),
                onTap: () => Navigator.pop(context, star),
              ),
              PlayerOut(:final player) => ListTile(
                leading: Icon(Icons.flag, color: colorOf(player)),
                title: Text(
                  players.isMe(player)
                      ? l.youOut
                      : l.playerOut(l.player(player, players)),
                ),
              ),
            },
        ],
      ),
    );
  }
}
