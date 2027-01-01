import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:wrs_core/wrs_core.dart';

import '../l10n/app_localizations.dart';
import '../session/advisor.dart';
import '../session/game_session.dart';
import '../session/save_store.dart';
import '../texts.dart';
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

  /// The places after the first one, which is always a human. Null is a
  /// computer of any kind.
  final List<Seat?> _others = [null, null, null];

  final _address = TextEditingController(), _model = TextEditingController();

  /// Whether the language model has answered; null if it was not asked.
  bool? _answers;

  bool get _needsModel => _others.take(_players - 1).contains(Seat.model);
  ModelServer get _server => ModelServer(_address.text, _model.text.trim());

  @override
  void initState() {
    super.initState();
    unawaited(_loadServer());
    unawaited(_loadSetup());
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
      ),
    );
    if (!mounted || last == null || _isChanged) return;
    setState(() {
      _config = last.config;
      _others.setAll(0, last.others);
    });
  }

  /// Whether the player was faster than the storage.
  bool get _isChanged =>
      _config != standardOptions || _others.any((s) => s != null);

  Future<void> _loadServer() async {
    final server = await widget.store.modelServer();
    if (!mounted) return;
    _address.text = server.address;
    _model.text = server.model;
  }

  @override
  void dispose() {
    _address.dispose();
    _model.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final answers = await HttpAdvisor.check(_server);
    if (mounted) setState(() => _answers = answers);
  }

  void _start() {
    if (_needsModel) unawaited(widget.store.setModelServer(_server));
    unawaited(
      widget.store.setLastSetup('device', {
        'config': _config.toJson(),
        'others': [for (final s in _others) s?.name],
      }),
    );
    final random = Random();
    final computers = Seat.values.where((s) => s.character != null).toList();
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.newGame)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Choice(
                  title: l.players,
                  values: const [2, 3, 4],
                  selected: _players,
                  name: (n) => '$n',
                  onChanged: (n) =>
                      setState(() => _config = _config.copyWith(players: n)),
                ),
                Place(player: 0, child: Text(l.seatName(Seat.human))),
                for (var i = 0; i < _players - 1; i++)
                  Place(
                    player: i + 1,
                    child: DropdownButton<Seat?>(
                      isExpanded: true,
                      value: _others[i],
                      items: [
                        for (final s in [null, ...Seat.values])
                          DropdownMenuItem(
                            value: s,
                            child: Text(l.seatName(s)),
                          ),
                      ],
                      onChanged: (s) => setState(() => _others[i] = s),
                    ),
                  ),
                if (_needsModel) ...[
                  TextField(
                    controller: _address,
                    keyboardType: TextInputType.url,
                    decoration: InputDecoration(
                      labelText: l.modelAddress,
                      helperText: l.modelAddressHint,
                      helperMaxLines: 4,
                    ),
                    onChanged: (_) => setState(() => _answers = null),
                  ),
                  TextField(
                    controller: _model,
                    decoration: InputDecoration(labelText: l.modelName),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OutlinedButton(onPressed: _check, child: Text(l.check)),
                      if (_answers case final answers?)
                        Text(answers ? l.modelAnswers : l.modelSilent),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                GameOptions(
                  config: _config,
                  onChanged: (c) => setState(() => _config = c),
                ),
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
