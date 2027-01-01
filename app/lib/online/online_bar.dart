import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../texts.dart';
import '../theme.dart';
import 'online_session.dart';

/// One line about the others and the time that is left. A tap tells more.
class OnlineBar extends StatefulWidget {
  const OnlineBar({super.key, required this.session, required this.onTap});

  final OnlineSession session;
  final VoidCallback onTap;

  @override
  State<OnlineBar> createState() => _OnlineBarState();
}

class _OnlineBarState extends State<OnlineBar> {
  late final Timer _clock;
  Duration? _shown;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      final left = widget.session.timeLeft;
      final last = _shown;
      if (left == null || last == null) return;
      // Seconds only count at the end.
      if (left.inMinutes != last.inMinutes || left.inMinutes == 0) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final session = widget.session, players = session.players;
    final left = _shown = session.isOver ? null : session.timeLeft;
    String names(Iterable<int> seats) =>
        seats.map((p) => l.player(p, players)).join(', ');
    final ready = [
      for (final (i, s) in session.info.seats.indexed)
        if (players.seats[i].character == null &&
            i != session.info.seat &&
            s.ready &&
            session.view.alive[i])
          i,
    ];
    final (text, color) = switch (null) {
      _ when !session.online => (l.noConnection, warningOf(context)),
      _ when session.isOver => (l.finished, null),
      _ when session.me.away => (l.computerForYou, warningOf(context)),
      _ when session.isReady => (l.waitingFor(names(session.missing)), null),
      _ when ready.isNotEmpty => (l.othersReady(names(ready)), null),
      _ => (l.statusYourTurn, null),
    };
    return InkWell(
      onTap: widget.onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 36),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            children: [
              Icon(
                session.online ? Icons.people_outline : Icons.cloud_off,
                size: 18,
                color: color,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: color),
                ),
              ),
              if (left != null)
                Text(
                  l.timeLeft(left),
                  style: TextStyle(
                    color: left.inMinutes < 1 ? warningOf(context) : null,
                  ),
                ),
              const Icon(Icons.expand_more, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}
