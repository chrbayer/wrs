import 'package:turn_frame_app/turn_frame_app.dart' hide request;
import 'package:material_ui/material_ui.dart';
import 'package:wrs_protocol/client.dart';

import '../l10n/app_localizations.dart';
import '../texts.dart';
import '../theme.dart';
import 'online_session.dart';
import 'request.dart';

/// Who takes part in a running game and how they are doing.
class PlayersSheet extends StatelessWidget {
  const PlayersSheet({super.key, required this.session});

  final OnlineSession session;

  Future<void> _replace(BuildContext context, int seat) async {
    final l = AppLocalizations.of(context);
    final name = session.info.seats[seat].name;
    final sure = await confirm(
      context,
      text: l.newTicketQuestion(name),
      action: l.newTicket,
    );
    if (!sure || !context.mounted) return;
    final ticket = await request(
      context,
      session.server,
      (api) => api.replaceTicket(session.ticket, seat),
    );
    if (ticket == null || !context.mounted) return;
    await shareTicket(context, name, GameLink.ticket(session.server, ticket));
  }

  Future<void> _handOver(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final sure = await confirm(
      context,
      text: l.handOverQuestion,
      action: l.handOver,
    );
    if (sure) session.handOver();
  }

  String _status(AppLocalizations l, int index, SeatInfo seat) => [
    if (!session.view.alive[index])
      l.isOut
    else if (seat.kind != SeatKind.human)
      l.computer
    else if (seat.away)
      l.seatAway
    else ...[
      seat.ready ? l.seatReady : l.seatPlanning,
      seat.connected ? l.seatConnected : l.seatOffline,
      if (seat.missed > 0) l.missedN(seat.missed),
    ],
  ].join(' · ');

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) {
      final l = AppLocalizations.of(context);
      final info = session.info;
      return SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 12),
          children: [
            ListTile(
              title: Text(
                l.players,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              subtitle: Text(
                '${l.timeForRound}: ${l.limit(info.limitSeconds)}',
              ),
              trailing: IconButton(
                tooltip: l.close,
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ),
            for (final (i, seat) in info.seats.indexed)
              ListTile(
                leading: Icon(
                  Icons.circle,
                  size: 14,
                  color: markOf(context, i),
                ),
                title: Text(l.player(i, session.players)),
                subtitle: Text(_status(l, i, seat)),
                trailing:
                    info.isCreator && i != 0 && seat.kind == SeatKind.human
                    ? IconButton(
                        onPressed: () => _replace(context, i),
                        icon: const Icon(Icons.key),
                        tooltip: l.newTicket,
                      )
                    : null,
              ),
            if (!session.isOver)
              info.me.away
                  ? ListTile(
                      leading: const Icon(Icons.person),
                      title: Text(l.takeOver),
                      onTap: session.takeOver,
                    )
                  : ListTile(
                      leading: const Icon(Icons.smart_toy_outlined),
                      title: Text(l.handOver),
                      onTap: () => _handOver(context),
                    ),
            ListTile(
              leading: const Icon(Icons.qr_code),
              title: Text(l.otherDevice),
              onTap: () => shareTicket(
                context,
                l.otherDevice,
                GameLink.ticket(session.server, session.ticket),
              ),
            ),
          ],
        ),
      );
    },
  );
}
