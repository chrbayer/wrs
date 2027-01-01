import 'package:wrs_protocol/wrs_protocol.dart';
import 'package:material_ui/material_ui.dart';
import 'package:turn_frame_app/turn_frame_app.dart'
    show OnlineTicket, webServer;

import '../l10n/app_localizations.dart';
import 'join_screen.dart';
import 'online_game_screen.dart';
import 'online_store.dart';

/// The page for a link the app was opened with; null for all other routes.
Route<void>? linkRoute(String? name, OnlineStore store) {
  if (name == null) return null;
  final link = GameLink.parse(name, here: webServer);
  if (link == null) return null;
  return MaterialPageRoute<void>(
    builder: (_) => link.ticket != null && link.server != null
        ? TicketScreen(link: link, store: store)
        : JoinScreen(link: link, store: store),
  );
}

/// Asks before a seat moves to this device. Games that are on it already
/// open at once.
class TicketScreen extends StatefulWidget {
  const TicketScreen({super.key, required this.link, required this.store});

  final GameLink link;
  final OnlineStore store;

  @override
  State<TicketScreen> createState() => _TicketScreenState();
}

class _TicketScreenState extends State<TicketScreen> {
  bool _unknown = false;

  @override
  void initState() {
    super.initState();
    _openKnown();
  }

  Future<void> _openKnown() async {
    final known = (await widget.store.tickets())
        .where((t) => t.ticket == widget.link.ticket)
        .firstOrNull;
    if (!mounted) return;
    known == null ? setState(() => _unknown = true) : _open(known);
  }

  /// Closes whatever was open: one ticket allows only one connection.
  void _open(OnlineTicket ticket) => Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute<void>(
      builder: (_) => OnlineGameScreen(ticket: ticket, store: widget.store),
    ),
    (route) => route.isFirst,
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    if (!_unknown) return const Scaffold();
    return Scaffold(
      appBar: AppBar(),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FilledButton(
                onPressed: () async {
                  final link = widget.link;
                  final ticket = OnlineTicket(link.server!, link.ticket!);
                  await widget.store.add(ticket);
                  if (mounted) _open(ticket);
                },
                child: Text(l.reconnect),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
