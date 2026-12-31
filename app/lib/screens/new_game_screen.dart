import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:wrs_core/wrs_core.dart';

import '../l10n/app_localizations.dart';
import '../session/game_session.dart';
import '../texts.dart';

/// Returns the new game, or nothing.
class NewGameScreen extends StatefulWidget {
  const NewGameScreen({super.key});

  @override
  State<NewGameScreen> createState() => _NewGameScreenState();
}

class _NewGameScreenState extends State<NewGameScreen> {
  int _opponents = 1;
  GalaxySize _size = GalaxySize.medium;
  Victory _victory = Victory.dominance75;
  Balance _balance = Balance.standard;
  bool _fog = true, _uprisings = true;

  void _start() {
    final state = newGame(
      GameConfig(
        seed: Random().nextInt(1 << 32),
        players: _opponents + 1,
        size: _size,
        victory: _victory,
        fog: _fog,
        balance: _balance,
        uprisings: _uprisings,
      ),
    );
    Navigator.pop(
      context,
      LocalSession(
        id: DateTime.now().microsecondsSinceEpoch.toRadixString(36),
        state: state,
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
                  title: l.opponents,
                  values: const [1, 2, 3],
                  selected: _opponents,
                  name: (n) => '$n',
                  onChanged: (n) => setState(() => _opponents = n),
                ),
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
