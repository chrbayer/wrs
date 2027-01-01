import 'package:material_ui/material_ui.dart';
import 'package:wrs_core/wrs_core.dart';
import 'package:wrs_protocol/wrs_protocol.dart' show Notice;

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
    this.notices = const [],
    this.round,
  });

  final PlayerView view;
  final Players players;
  final List<GameEvent> events;

  /// About the players of an online game.
  final List<Notice> notices;

  /// Null if the report may be about several rounds.
  final int? round;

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
              [l.report, if (round case final r?) l.roundN(r)].join(' · '),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            trailing: IconButton(
              tooltip: l.close,
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close),
            ),
          ),
          if (events.isEmpty && notices.isEmpty)
            ListTile(title: Text(l.nothingHappened)),
          for (final notice in notices)
            ListTile(
              leading: Icon(
                Icons.person_outline,
                color: markOf(context, notice.seat),
              ),
              title: Text(l.notice(notice, players)),
            ),
          for (final event in events)
            switch (event) {
              final Battle battle => _BattleTile(
                battle: battle,
                name: name(battle.star),
                players: players,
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
                  leading: Icon(Icons.campaign, color: warningOf(context)),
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
                leading: Icon(Icons.handshake, color: markOf(context, player)),
                title: Text(
                  l.pactNews(change, l.player(player, players), round),
                ),
              ),
              Gift(:final star, :final from, :final force) => ListTile(
                leading: Icon(
                  Icons.card_giftcard,
                  color: markOf(context, from),
                ),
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
                leading: Icon(Icons.flag, color: markOf(context, player)),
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

/// A battle in a few words, and with all numbers when it is opened.
class _BattleTile extends StatefulWidget {
  const _BattleTile({
    required this.battle,
    required this.name,
    required this.players,
  });

  final Battle battle;
  final String name;
  final Players players;

  @override
  State<_BattleTile> createState() => _BattleTileState();
}

class _BattleTileState extends State<_BattleTile> {
  bool _open = false;

  String _attackers(AppLocalizations l, Stage s) => [
    l.player(s.attacker, widget.players),
    if (s.helper case final helper?) l.player(helper, widget.players),
  ].join(' + ');

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final battle = widget.battle;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          leading: Icon(Icons.flash_on, color: markOf(context, battle.holder)),
          title: Text(l.battleAt(widget.name)),
          subtitle: Text(
            [
              for (final s in battle.stages) ...[
                l.stage(
                  _attackers(l, s),
                  l.forceText(s.attackers),
                  l.player(s.defender, widget.players),
                  l.forceText(s.defenders),
                ),
                l.stageResult(s, widget.players),
              ],
              if (battle.rateLost > 0) l.rateLost(battle.rateLost),
            ].join('\n'),
          ),
          trailing: IconButton(
            tooltip: l.details,
            onPressed: () => setState(() => _open = !_open),
            icon: Icon(_open ? Icons.expand_less : Icons.expand_more),
          ),
          onTap: () => Navigator.pop(context, battle.star),
        ),
        if (_open)
          for (final s in battle.stages)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: _numbers(context, l, s),
            ),
      ],
    );
  }

  Widget _numbers(BuildContext context, AppLocalizations l, Stage s) {
    final small = Theme.of(context).textTheme.bodySmall!;
    TableRow row(String what, String attackers, String defenders) => TableRow(
      children: [
        for (final (i, text) in [what, attackers, defenders].indexed)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
            child: Text(text, style: i == 0 ? small : null),
          ),
      ],
    );
    final fought = s.attackers - s.shotDown;
    return Table(
      border: TableBorder(
        horizontalInside: BorderSide(color: Theme.of(context).dividerColor),
      ),
      children: [
        row(
          '',
          '${l.attackers}: ${_attackers(l, s)}',
          '${l.defenders}: ${l.player(s.defender, widget.players)}',
        ),
        row(l.sent, l.forceText(s.attackers), l.forceText(s.defenders)),
        if (s.morale < 100) row(l.morale, l.percent(s.morale), ''),
        if (!s.shotDown.isEmpty)
          row(l.lostToBatteries, l.forceText(s.shotDown), ''),
        if (s.batteriesLost > 0)
          row(l.batteriesDestroyed, '', l.batteriesN(s.batteriesLost)),
        row(
          l.lostInBattle,
          l.forceText(fought - s.attackersLeft),
          l.forceText(s.defenders - s.defendersLeft),
        ),
        row(
          l.leftOver,
          l.forceText(s.attackersLeft),
          l.forceText(s.defendersLeft),
        ),
      ],
    );
  }
}
