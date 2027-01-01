import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../online/online_games.dart';
import '../online/online_store.dart';
import '../session/game_session.dart';
import '../session/save_store.dart';
import '../texts.dart';
import '../version.dart';
import 'dialogs.dart';
import 'game_screen.dart';
import 'manual_screen.dart';
import 'new_game_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.store, required this.online});

  final SaveStore store;
  final OnlineStore online;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<SaveInfo> _games = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final games = await widget.store.list();
    if (mounted) setState(() => _games = games);
  }

  Future<void> _play(LocalSession session) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => GameScreen(session: session, store: widget.store),
      ),
    );
    await _refresh();
  }

  Future<void> _new() async {
    final session = await Navigator.push(
      context,
      MaterialPageRoute<LocalSession>(
        builder: (_) => NewGameScreen(store: widget.store),
      ),
    );
    if (session != null && mounted) await _play(session);
  }

  Future<void> _open(String id) async {
    final session = await widget.store.load(id);
    if (!mounted) return;
    if (session != null) return _play(session);
    showMessage(context, AppLocalizations.of(context).loadFailed);
  }

  Future<void> _delete(String id) async {
    final l = AppLocalizations.of(context);
    final sure = await confirm(
      context,
      text: l.deleteQuestion,
      action: l.delete,
    );
    if (!sure) return;
    await widget.store.delete(id);
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final latest = _games.where((g) => !g.isOver).firstOrNull;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const SizedBox(height: 24),
                Text(
                  l.appTitle,
                  style: text.headlineLarge,
                  textAlign: TextAlign.center,
                ),
                Text(
                  appVersion,
                  style: text.bodySmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                if (latest != null) ...[
                  FilledButton.icon(
                    onPressed: () => _open(latest.id),
                    icon: const Icon(Icons.play_arrow),
                    label: Text(
                      '${l.continueGame} · ${l.roundN(latest.round)}',
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                latest == null
                    ? FilledButton(onPressed: _new, child: Text(l.newGame))
                    : OutlinedButton(onPressed: _new, child: Text(l.newGame)),
                const SizedBox(height: 8),
                OnlineGames(store: widget.online),
                TextButton.icon(
                  onPressed: () => ManualScreen.open(context),
                  icon: const Icon(Icons.menu_book),
                  label: Text(l.manual),
                ),
                TextButton.icon(
                  onPressed: () => showLicensePage(
                    context: context,
                    applicationName: l.appTitle,
                    applicationVersion: appVersion,
                    applicationLegalese: l.legalese(sourceCode),
                  ),
                  icon: const Icon(Icons.info_outline),
                  label: Text(l.licenses),
                ),
                const SizedBox(height: 16),
                Text(l.savedGames, style: text.titleMedium),
                if (_games.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(l.noSavedGames),
                  ),
                for (final g in _games)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      [
                        l.roundN(g.round),
                        l.playersN(g.players),
                        l.size(g.size),
                      ].join(' · '),
                    ),
                    subtitle: g.isOver ? Text(l.finished) : null,
                    trailing: IconButton(
                      tooltip: l.delete,
                      onPressed: () => _delete(g.id),
                      icon: const Icon(Icons.delete_outline),
                    ),
                    onTap: () => _open(g.id),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
