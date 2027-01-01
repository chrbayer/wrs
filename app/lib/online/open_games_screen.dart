import 'dart:async';

import 'package:turn_frame_app/turn_frame_app.dart' hide request;
import 'package:wrs_protocol/client.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../texts.dart';
import 'create_screen.dart';
import 'online_game_screen.dart';
import 'online_store.dart';
import 'request.dart';

/// Waiting games on a server that anybody may join.
class OpenGamesScreen extends StatefulWidget {
  const OpenGamesScreen({super.key, required this.store});
  final OnlineStore store;

  @override
  State<OpenGamesScreen> createState() => _OpenGamesScreenState();
}

class _OpenGamesScreenState extends State<OpenGamesScreen> {
  static const _every = Duration(seconds: 15);

  final _server = TextEditingController();
  final _name = TextEditingController();
  final _nameFocus = FocusNode();
  late final AppLifecycleListener _lifecycle;
  bool _nameMissing = false;
  bool _busy = false;
  Timer? _timer;

  /// The server the list is from.
  Uri? _asked;

  /// Null until the server has answered.
  List<OpenGame>? _games;
  String? _problem;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: _refresh,
      onHide: () => _timer?.cancel(),
    );
    _fill();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    _server.dispose();
    _name.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  Future<void> _fill() async {
    final server = await widget.store.lastServer();
    final name = await widget.store.lastName();
    if (!mounted) return;
    _server.text = server;
    _name.text = name;
    _server.addListener(_serverChanged);
    await _refresh();
  }

  void _serverChanged() {
    if (serverAddress(_server.text) == _asked) return;
    _timer?.cancel();
    setState(() {
      _asked = null;
      _games = null;
      _problem = null;
    });
    // Not with every single letter.
    _timer = Timer(const Duration(seconds: 1), _refresh);
  }

  Future<void> _refresh() async {
    _timer?.cancel();
    final server = serverAddress(_server.text);
    if (server == null) return;
    final l = AppLocalizations.of(context);
    final api = openApi(server);
    List<OpenGame>? games;
    String? problem;
    try {
      games = await api.openGames();
    } on ServerException catch (e) {
      problem = l.serverError(e.error);
    } on Unreachable {
      problem = l.unreachable;
    } finally {
      api.close();
    }
    // Meanwhile somebody may have typed another address.
    if (!mounted || serverAddress(_server.text) != server) return;
    setState(() {
      _asked = server;
      _games = games;
      _problem = problem;
    });
    _timer?.cancel();
    _timer = Timer(_every, () {
      if (ModalRoute.of(context)?.isCurrent ?? true) _refresh();
    });
  }

  Future<void> _join(OpenGame game) async {
    final server = _asked;
    if (server == null) return;
    final name = _name.text.trim();
    setState(() => _nameMissing = name.isEmpty);
    if (_nameMissing) return askFor(_nameFocus);
    setState(() => _busy = true);
    await widget.store.remember(server, name);
    if (!mounted) return;
    final ticket = await request(
      context,
      server,
      (api) => api.joinOpen(game.id, name),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    // Somebody else may have been faster.
    if (ticket == null) return _refresh();
    final entry = OnlineTicket(server, ticket, names: [name]);
    await widget.store.add(entry);
    if (!mounted) return;
    await Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(
        builder: (_) => OnlineGameScreen(ticket: entry, store: widget.store),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final games = _games;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.openGames),
        actions: [
          IconButton(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
            tooltip: l.refresh,
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l.openGamesHint),
                  ServerField(_server),
                  NameField(
                    _name,
                    focusNode: _nameFocus,
                    isMissing: _nameMissing,
                  ),
                  const SizedBox(height: 16),
                  if (serverAddress(_server.text) == null)
                    Text(l.serverInvalid)
                  else if (_problem case final problem?)
                    Text(problem)
                  else if (games == null)
                    const Center(child: CircularProgressIndicator())
                  else if (games.isEmpty) ...[
                    Text(l.openGamesNone),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.pushReplacement(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              CreateScreen(store: widget.store, visible: true),
                        ),
                      ),
                      icon: const Icon(Icons.public),
                      label: Text(l.createOnline),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                    ),
                  ] else
                    for (final game in games)
                      _GameCard(
                        game,
                        key: ValueKey(game.id),
                        onJoin: _busy ? null : () => _join(game),
                      ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard(this.game, {super.key, required this.onJoin});
  final OpenGame game;
  final VoidCallback? onJoin;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    int count(SeatKind kind) => game.seats.where((k) => k == kind).length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 4,
          children: [
            Text(
              l.playersN(game.seats.length),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(l.settings(game.config)),
            Text('${l.timeForRound}: ${l.limit(game.limitSeconds)}'),
            Text(
              [
                l.humansN(count(SeatKind.human)),
                l.freeN(game.freeSeats),
                if (count(SeatKind.open) case final n when n > 0) l.invitedN(n),
                if (count(SeatKind.computer) case final n when n > 0)
                  l.computersN(n),
              ].join(' · '),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(onPressed: onJoin, child: Text(l.join)),
            ),
          ],
        ),
      ),
    );
  }
}
