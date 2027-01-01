import 'dart:async';

import 'package:turn_frame_app/turn_frame_app.dart' hide request;
import 'package:material_ui/material_ui.dart';
import 'package:wrs_core/wrs_core.dart';
import 'package:wrs_protocol/client.dart';

import '../l10n/app_localizations.dart';
import '../screens/game_options.dart';
import '../session/game_session.dart';
import '../texts.dart';
import 'online_game_screen.dart';
import 'online_store.dart';
import 'request.dart';

class CreateScreen extends StatefulWidget {
  const CreateScreen({super.key, required this.store, this.visible = false});
  final OnlineStore store;

  /// Whether to begin with a game that everybody can see.
  final bool visible;

  @override
  State<CreateScreen> createState() => _CreateScreenState();
}

class _CreateScreenState extends State<CreateScreen> {
  static const _limits = [null, 5 * 60, 3600, 24 * 3600, 3 * 86400, 7 * 86400];
  static const _kinds = [
    SeatKind.open,
    SeatKind.computer,
    SeatKind.balanced,
    SeatKind.rush,
    SeatKind.fortress,
    SeatKind.economy,
  ];

  final _server = TextEditingController();
  final _name = TextEditingController();
  final _password = TextEditingController();
  final _nameFocus = FocusNode();
  bool _serverMissing = false,
      _nameMissing = false,
      _askPassword = false,
      _busy = false;

  /// The places after the first one, which belongs to the creator.
  final List<SeatKind> _others = List.filled(3, SeatKind.open);
  ViewConfig _config = standardOptions;
  int? _limit = 24 * 3600;

  /// Whether the game is in the list of open games.
  late bool _visible = widget.visible;

  /// Seats in it that are kept for friends all the same.
  final Set<int> _invited = {};

  int get _count => _config.players - 1;

  List<SeatKind> get _suited => [
    for (final k in _kinds)
      if (k != SeatKind.fortress || !_config.rules.isBasic) k,
  ];

  void _change(ViewConfig config) => setState(() {
    _config = config;
    for (final (i, k) in _others.indexed) {
      if (!_suited.contains(k)) _others[i] = SeatKind.computer;
    }
  });

  @override
  void initState() {
    super.initState();
    unawaited(_fill());
  }

  Future<void> _fill() async {
    final server = await widget.store.lastServer();
    final name = await widget.store.lastName();
    final last = await widget.store.saves.lastSetup(
      'online',
      (j) => (
        config: ViewConfig.fromJson(j['config'] as Map<String, dynamic>),
        others: [
          for (final k in j['others'] as List)
            _kinds.firstWhere((kind) => kind.name == k),
        ],
        limit: _limits.firstWhere((s) => s == j['limit']),
      ),
    );
    if (!mounted) return;
    // Unless the player was faster than the storage.
    if (last != null && _config == standardOptions) {
      setState(() {
        _config = last.config;
        _others.setAll(0, last.others);
        _limit = last.limit;
      });
    }
    if (_server.text.isEmpty) _server.text = server;
    if (_name.text.isEmpty) _name.text = name;
  }

  @override
  void dispose() {
    _server.dispose();
    _name.dispose();
    _password.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final server = serverAddress(_server.text);
    setState(() => _serverMissing = server == null);
    if (server == null) return;
    final name = _name.text.trim();
    setState(() => _nameMissing = name.isEmpty);
    if (_nameMissing) return askFor(_nameFocus);
    setState(() => _busy = true);
    await widget.store.remember(server, name);
    // Not whether everybody can see it, so that no game for friends becomes
    // public unnoticed.
    await widget.store.saves.setLastSetup('online', {
      'config': _config.toJson(),
      'others': [for (final k in _others) k.name],
      'limit': _limit,
    });
    if (!mounted) return;
    final ticket = await request(context, server, (api) async {
      // Ask before the attempt, as wrong passwords are counted.
      if (!_askPassword && await api.needsPassword()) {
        if (mounted) setState(() => _askPassword = true);
        return null;
      }
      return api.create(
        GameRequest(
          name: name,
          others: [
            for (var i = 0; i < _count; i++)
              _isForAll(i) ? SeatKind.forAll : _others[i],
          ],
          config: _config,
          limitSeconds: _limit,
          password: _password.text,
        ),
      );
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (ticket == null) return;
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

  /// Whether anybody may join on the seat of [_others] number [i].
  bool _isForAll(int i) =>
      _visible && _others[i] == SeatKind.open && !_invited.contains(i);

  String _kindName(AppLocalizations l, SeatKind kind) => switch (kind) {
    SeatKind.open => l.seatOpen,
    // The names are the same, apart from the one for any kind.
    _ => l.seatName(Seat.values.asNameMap()[kind.name]),
  };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final others = [for (var i = 0; i < _count; i++) i];
    final small = Theme.of(context).textTheme.bodySmall;
    return OnlineForm(
      title: l.createOnline,
      action: l.createGame,
      busy: _busy,
      onSubmit: _create,
      children: [
        ServerField(_server, isMissing: _serverMissing),
        if (_askPassword)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: TextField(
              controller: _password,
              obscureText: true,
              autofocus: true,
              decoration: InputDecoration(
                border: const OutlineInputBorder(),
                labelText: l.serverPassword,
              ),
            ),
          ),
        NameField(_name, focusNode: _nameFocus, isMissing: _nameMissing),
        const SizedBox(height: 16),
        RulesChoice(config: _config, onChanged: _change),
        Choice(
          title: l.players,
          values: const [2, 3, 4],
          selected: _config.players,
          name: (n) => '$n',
          onChanged: (n) =>
              setState(() => _config = _config.copyWith(players: n)),
        ),
        Place(player: 0, child: Text(l.you)),
        for (final i in others) ...[
          Place(
            player: i + 1,
            child: DropdownButton<SeatKind>(
              isExpanded: true,
              value: _others[i],
              items: [
                for (final k in _suited)
                  DropdownMenuItem(value: k, child: Text(_kindName(l, k))),
              ],
              onChanged: (k) => setState(() => _others[i] = k!),
            ),
          ),
          if (_visible && _others[i] == SeatKind.open)
            Padding(
              padding: const EdgeInsets.only(left: 26, bottom: 8),
              child: Wrap(
                spacing: 8,
                children: [
                  for (final forAll in [true, false])
                    ChoiceChip(
                      label: Text(
                        forAll ? l.seatFreeForAll : l.seatFreeInvited,
                      ),
                      selected: _isForAll(i) == forAll,
                      onSelected: (_) => setState(
                        () => forAll ? _invited.remove(i) : _invited.add(i),
                      ),
                    ),
                ],
              ),
            ),
        ],
        if (others.any((i) => _others[i] == SeatKind.open))
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l.visibleToAll),
            subtitle: Text(l.visibleToAllHint),
            value: _visible,
            onChanged: (on) => setState(() => _visible = on),
          ),
        const SizedBox(height: 8),
        Choice(
          title: l.timeForRound,
          values: _limits,
          selected: _limit,
          name: l.limit,
          hint: l.limitHint,
          onChanged: (s) => setState(() => _limit = s),
        ),
        if (_limit == null && others.any(_isForAll))
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Text(l.visibleNeedsLimit, style: small),
          ),
        GameOptions(config: _config, onChanged: _change),
      ],
    );
  }
}
