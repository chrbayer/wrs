import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:wrs_core/wrs_core.dart';

import '../l10n/app_localizations.dart';
import '../session/advisor.dart';
import '../session/game_session.dart';
import '../session/save_store.dart';
import '../texts.dart';
import '../theme.dart';

/// Returns the new game, or nothing.
class NewGameScreen extends StatefulWidget {
  const NewGameScreen({super.key, required this.store});

  final SaveStore store;

  @override
  State<NewGameScreen> createState() => _NewGameScreenState();
}

class _NewGameScreenState extends State<NewGameScreen> {
  int _players = 2;

  /// The places after the first one, which is always a human. Null is a
  /// computer of any kind.
  final List<Seat?> _others = [null, null, null];
  GalaxySize _size = GalaxySize.medium;
  Victory _victory = Victory.dominance75;
  Balance _balance = Balance.standard;
  bool _fog = true, _uprisings = true, _pacts = true;

  final _address = TextEditingController(), _model = TextEditingController();

  /// Whether the language model has answered; null if it was not asked.
  bool? _answers;

  bool get _needsModel => _others.take(_players - 1).contains(Seat.model);
  ModelServer get _server => ModelServer(_address.text, _model.text.trim());

  @override
  void initState() {
    super.initState();
    unawaited(_loadServer());
  }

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
    final random = Random();
    final computers = Seat.values.where((s) => s.character != null).toList();
    final state = newGame(
      GameConfig(
        seed: random.nextInt(1 << 32),
        players: _players,
        size: _size,
        victory: _victory,
        fog: _fog,
        balance: _balance,
        uprisings: _uprisings,
        pacts: _pacts,
      ),
    );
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
                _Choice(
                  title: l.players,
                  values: const [2, 3, 4],
                  selected: _players,
                  name: (n) => '$n',
                  onChanged: (n) => setState(() => _players = n),
                ),
                _Place(player: 0, child: Text(l.seatName(Seat.human))),
                for (var i = 0; i < _players - 1; i++)
                  _Place(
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
                _Choice(
                  title: l.galaxy,
                  values: GalaxySize.values,
                  selected: _size,
                  name: l.size,
                  onChanged: (s) => setState(() => _size = s),
                ),
                _Choice(
                  title: l.goal,
                  values: Victory.values,
                  selected: _victory,
                  name: l.goalName,
                  hint: l.goalHint(_victory),
                  onChanged: (v) => setState(() => _victory = v),
                ),
                _Choice(
                  title: l.balance,
                  values: Balance.values,
                  selected: _balance,
                  name: l.balanceName,
                  hint: l.balanceHint(_balance.defense),
                  onChanged: (b) => setState(() => _balance = b),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l.fog),
                  subtitle: Text(l.fogHint),
                  value: _fog,
                  onChanged: (on) => setState(() => _fog = on),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l.uprisings),
                  subtitle: Text(l.uprisingsHint),
                  value: _uprisings,
                  onChanged: (on) => setState(() => _uprisings = on),
                ),
                if (_players > 2)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l.pacts),
                    subtitle: Text(l.pactsHint),
                    value: _pacts,
                    onChanged: (on) => setState(() => _pacts = on),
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

/// Who plays with which colour.
class _Place extends StatelessWidget {
  const _Place({required this.player, required this.child});

  final int player;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 48,
    child: Row(
      children: [
        Icon(Icons.circle, size: 14, color: colorOf(player)),
        const SizedBox(width: 12),
        Expanded(child: child),
      ],
    ),
  );
}

class _Choice<T> extends StatelessWidget {
  const _Choice({
    required this.title,
    required this.values,
    required this.selected,
    required this.name,
    required this.onChanged,
    this.hint,
  });

  final String title;
  final List<T> values;
  final T selected;
  final String Function(T) name;
  final void Function(T) onChanged;
  final String? hint;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final v in values)
              ChoiceChip(
                label: Text(name(v)),
                selected: v == selected,
                onSelected: (_) => onChanged(v),
              ),
          ],
        ),
        if (hint case final hint?)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(hint, style: Theme.of(context).textTheme.bodySmall),
          ),
      ],
    ),
  );
}
