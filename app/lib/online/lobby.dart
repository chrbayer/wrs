import 'package:turn_frame_app/turn_frame_app.dart' hide request;
import 'package:wrs_protocol/wrs_protocol.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../theme.dart';
import '../texts.dart';
import 'online_session.dart';
import 'online_store.dart';
import 'request.dart';

/// Waiting for the others before the game starts.
class Lobby extends StatefulWidget {
  const Lobby({super.key, required this.session, required this.store});

  final OnlineSession session;
  final OnlineStore store;

  @override
  State<Lobby> createState() => _LobbyState();
}

class _LobbyState extends State<Lobby> {
  bool _busy = false;

  OnlineSession get _session => widget.session;

  Future<void> _start() async {
    setState(() => _busy = true);
    await request(
      context,
      _session.server,
      (api) => api.start(_session.ticket),
    );
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _leave() async {
    final l = AppLocalizations.of(context);
    final sure = await confirm(
      context,
      text: _session.info.isCreator ? l.leaveCreatorQuestion : l.leaveQuestion,
      action: l.leaveGame,
    );
    if (!sure || !mounted) return;
    final navigator = Navigator.of(context);
    final done = await request(context, _session.server, (api) async {
      await api.leave(_session.ticket);
      return true;
    });
    if (done == null) return;
    await widget.store.remove(_session.ticket);
    if (navigator.mounted) navigator.popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final info = _session.info;
    final code = info.code;
    final link = code == null ? null : GameLink.join(_session.server, code);
    final listed = info.seats.any((s) => s.kind == SeatKind.forAll);
    return Scaffold(
      appBar: AppBar(title: Text(l.waitingForPlayers)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                if (link != null) ...[
                  Text(l.gameCode, textAlign: TextAlign.center),
                  SelectableText(
                    code!,
                    textAlign: TextAlign.center,
                    style: text.displaySmall?.copyWith(letterSpacing: 4),
                  ),
                  const SizedBox(height: 16),
                  Center(child: QrView('$link', size: 180)),
                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (canShare) ShareButton(l.inviteText('$link')),
                      CopyButton(link),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(l.inviteHint),
                  if (listed) ...[
                    const SizedBox(height: 8),
                    Text(l.listedHint),
                  ],
                ],
                const SizedBox(height: 16),
                for (final (i, seat) in info.seats.indexed)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.circle,
                      size: 14,
                      color: markOf(context, i),
                    ),
                    title: Text(switch (seat.kind) {
                      SeatKind.forAll => l.seatFreeForAll,
                      // Only where there are others, too.
                      SeatKind.open when listed => l.seatFreeInvited,
                      SeatKind.open => l.seatFree,
                      SeatKind.human => seat.name,
                      _ => l.computerN(
                        info.seats
                            .take(i + 1)
                            .where((s) => s.kind.isComputer)
                            .length,
                      ),
                    }),
                    trailing: i == info.seat ? Text(l.you) : null,
                  ),
                const SizedBox(height: 8),
                Text(l.settings(info.config)),
                Text('${l.timeForRound}: ${l.limit(info.limitSeconds)}'),
                const SizedBox(height: 24),
                if (info.isCreator) ...[
                  FilledButton(
                    onPressed: _busy ? null : _start,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(56),
                    ),
                    child: Text(l.startNow),
                  ),
                  if (info.seats.any((s) => s.kind.isFree))
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(l.startNowHint, textAlign: TextAlign.center),
                    ),
                ],
                TextButton(
                  onPressed: _busy ? null : _leave,
                  child: Text(l.leaveGame),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
