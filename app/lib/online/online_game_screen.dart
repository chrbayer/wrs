import 'dart:async';

import 'package:wrs_protocol/wrs_protocol.dart';
import 'package:material_ui/material_ui.dart';
import 'package:turn_frame_app/turn_frame_app.dart' show OnlineTicket;

import '../l10n/app_localizations.dart';
import '../screens/game_screen.dart';
import '../texts.dart';
import 'lobby.dart';
import 'online_session.dart';
import 'online_store.dart';

/// An online game from the waiting room to the end.
class OnlineGameScreen extends StatefulWidget {
  const OnlineGameScreen({
    super.key,
    required this.ticket,
    required this.store,
  });

  final OnlineTicket ticket;
  final OnlineStore store;

  @override
  State<OnlineGameScreen> createState() => _OnlineGameScreenState();
}

class _OnlineGameScreenState extends State<OnlineGameScreen> {
  late final _session = OnlineSession(
    openConnection(widget.ticket.server, widget.ticket.ticket),
  )..addListener(_changed);
  late final AppLifecycleListener _lifecycle;
  String _names = '';

  /// Nobody sees what arrives while the app is in the background.
  bool get _isOpen => switch (WidgetsBinding.instance.lifecycleState) {
    null || AppLifecycleState.resumed || AppLifecycleState.inactive => true,
    _ => false,
  };

  @override
  void initState() {
    super.initState();
    _names = widget.ticket.names.join('\n');
    _lifecycle = AppLifecycleListener(
      onResume: () {
        _session.check();
        _changed();
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _session.dispose();
    super.dispose();
  }

  void _changed() {
    if (_session.hasInfo) {
      final names = [
        for (final s in _session.info.seats)
          if (s.kind == SeatKind.human) s.name,
      ];
      if (names.join('\n') != _names) {
        _names = names.join('\n');
        unawaited(widget.store.rename(_session.ticket, names));
      }
      if (_isOpen && _session.hasStarted) {
        widget.store.alerts?.seen(_session.ticket, _session.info.round);
      }
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final error = _session.error;
    if (error != null) return _Problem(_session, error);
    if (_session.hasStarted) {
      return GameScreen(session: _session, store: widget.store.saves);
    }
    if (_session.hasInfo) {
      return Lobby(session: _session, store: widget.store);
    }
    return _Connecting(online: _session.online);
  }
}

class _Connecting extends StatelessWidget {
  const _Connecting({required this.online});
  final bool online;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 24),
          Text(AppLocalizations.of(context).connecting),
        ],
      ),
    ),
  );
}

class _Problem extends StatelessWidget {
  const _Problem(this.session, this.error);
  final OnlineSession session;
  final ServerError error;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l.serverError(error), textAlign: TextAlign.center),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: session.retry,
                child: Text(
                  error == ServerError.replaced ? l.reconnect : l.retry,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
