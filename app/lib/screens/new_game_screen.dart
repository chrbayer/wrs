import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:turn_frame_app/turn_frame_app.dart' show PlayerField;
import 'package:wrs_ai/wrs_ai.dart';
import 'package:wrs_core/wrs_core.dart';

import '../l10n/app_localizations.dart';
import '../session/game_session.dart';
import '../session/save_store.dart';
import '../texts.dart';
import '../theme.dart';
import 'game_options.dart';

/// Returns the new game, or nothing.
class NewGameScreen extends StatefulWidget {
  const NewGameScreen({super.key, required this.store});

  final SaveStore store;

  @override
  State<NewGameScreen> createState() => _NewGameScreenState();
}

class _NewGameScreenState extends State<NewGameScreen> {
  ViewConfig _config = standardOptions;
  int get _players => _config.players;

  List<Seat> get _seats {
    final suited = Character.suited(_config.rules);
    return [
      for (final s in Seat.values)
        if (s.character == null || suited.contains(s.character)) s,
    ];
  }

  void _change(ViewConfig config) => setState(() {
    _config = config;
    for (final (i, s) in _others.indexed) {
      if (!_seats.contains(s)) _others[i] = null;
    }
  });

  /// The places after the first one, which is always a human. Null is a
  /// computer of any kind.
  final List<Seat?> _others = [null, null, null];
  final _names = [for (var i = 0; i < 4; i++) TextEditingController()];

  @override
  void initState() {
    super.initState();
    unawaited(_loadSetup());
  }

  @override
  void dispose() {
    for (final c in _names) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadSetup() async {
    final last = await widget.store.lastSetup(
      'device',
      (j) => (
        config: ViewConfig.fromJson(j['config'] as Map<String, dynamic>),
        others: [
          for (final s in j['others'] as List)
            s == null ? null : Seat.values.byName(s as String),
        ],
        names: [...(j['names'] as List? ?? const []).cast<String>()],
      ),
    );
    if (!mounted || last == null || _isChanged) return;
    setState(() {
      _config = last.config;
      _others.setAll(0, last.others);
      for (final (i, name) in last.names.indexed) {
        _names[i].text = name;
      }
    });
  }

  /// Whether the player was faster than the storage.
  bool get _isChanged =>
      _config != standardOptions ||
      _others.any((s) => s != null) ||
      _names.any((c) => c.text.isNotEmpty);

  void _start() {
    unawaited(
      widget.store.setLastSetup('device', {
        'config': _config.toJson(),
        'others': [for (final s in _others) s?.name],
        'names': [for (final c in _names) c.text.trim()],
      }),
    );
    final random = Random();
    final computers = _seats.where((s) => s.character != null).toList();
    final state = newGame(_config.withSeed(random.nextInt(1 << 32)));
    Navigator.pop(
      context,
      LocalSession(
        id: DateTime.now().microsecondsSinceEpoch.toRadixString(36),
        state: state,
        seats: [
          Seat.human,
          for (final s in _others.take(_players - 1))
            s ?? computers[random.nextInt(computers.length)],
        ],
        names: [for (final c in _names.take(_players)) c.text.trim()],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final players = Players(0, [
      Seat.human,
      for (final s in _others.take(_players - 1)) s ?? Seat.balanced,
    ]);
    PlayerField field(int player, [Widget? kind]) => PlayerField(
      _names[player],
      hint: l.playerName(player, players),
      mark: Icon(Icons.circle, size: 14, color: markOf(context, player)),
      kind: kind,
    );
    return Scaffold(
      appBar: AppBar(title: Text(l.newGame)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                RulesChoice(config: _config, onChanged: _change),
                Choice(
                  title: l.players,
                  values: const [2, 3, 4],
                  selected: _players,
                  name: (n) => '$n',
                  onChanged: (n) =>
                      setState(() => _config = _config.copyWith(players: n)),
                ),
                field(0),
                for (var i = 0; i < _players - 1; i++)
                  field(
                    i + 1,
                    DropdownButtonFormField<Seat?>(
                      // The setup of the last game comes later, and other
                      // rules may take a kind away.
                      key: ValueKey((i, _others[i])),
                      isExpanded: true,
                      initialValue: _others[i],
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (final s in [null, ..._seats])
                          DropdownMenuItem(
                            value: s,
                            child: Text(
                              l.seatKind(s),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (s) => setState(() => _others[i] = s),
                    ),
                  ),
                const SizedBox(height: 16),
                GameOptions(config: _config, onChanged: _change),
                const SizedBox(height: 16),
                FilledButton(onPressed: _start, child: Text(l.start)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
