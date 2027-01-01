import 'package:material_ui/material_ui.dart';
import 'package:wrs_core/wrs_core.dart';

import '../l10n/app_localizations.dart';
import '../texts.dart';
import '../theme.dart';

/// What the forms for a new game begin with.
const standardOptions = ViewConfig(
  2,
  GalaxySize.medium,
  Victory.dominance75,
  true,
  Balance.standard,
  true,
  true,
  rules: RuleSet.standard,
);

extension ChangeOptions on ViewConfig {
  ViewConfig copyWith({
    int? players,
    GalaxySize? size,
    Victory? victory,
    bool? fog,
    Balance? balance,
    bool? uprisings,
    bool? pacts,
    RuleSet? rules,
  }) => ViewConfig(
    players ?? this.players,
    size ?? this.size,
    victory ?? this.victory,
    fog ?? this.fog,
    balance ?? this.balance,
    uprisings ?? this.uprisings,
    pacts ?? this.pacts,
    rules: rules ?? this.rules,
  );

  /// With everything that belongs to [rules].
  ViewConfig withRules(RuleSet rules) => rules == this.rules
      ? this
      : copyWith(
          rules: rules,
          fog: rules.suggestsFog,
          uprisings: true,
          pacts: true,
        );
}

class RulesChoice extends StatelessWidget {
  const RulesChoice({super.key, required this.config, required this.onChanged});

  final ViewConfig config;
  final void Function(ViewConfig config) onChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Choice(
      title: l.rules,
      values: RuleSet.values,
      selected: config.rules,
      name: l.rulesName,
      hint: l.rulesHint(config.rules),
      onChanged: (r) => onChanged(config.withRules(r)),
    );
  }
}

/// The other settings of a new game, on this device or online. Only those that
/// exist with its rules.
class GameOptions extends StatelessWidget {
  const GameOptions({super.key, required this.config, required this.onChanged});

  final ViewConfig config;
  final void Function(ViewConfig config) onChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Choice(
          title: l.galaxy,
          values: GalaxySize.values,
          selected: config.size,
          name: l.size,
          onChanged: (s) => onChanged(config.copyWith(size: s)),
        ),
        Choice(
          title: l.goal,
          values: Victory.values,
          selected: config.victory,
          name: l.goalName,
          hint: l.goalHint(config.victory),
          onChanged: (v) => onChanged(config.copyWith(victory: v)),
        ),
        Choice(
          title: l.balance,
          values: Balance.values,
          selected: config.balance,
          name: l.balanceName,
          hint: l.balanceHint(config.balance.defense),
          onChanged: (b) => onChanged(config.copyWith(balance: b)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l.fog),
          subtitle: Text(l.fogHint),
          value: config.fog,
          onChanged: (on) => onChanged(config.copyWith(fog: on)),
        ),
        if (!config.rules.isBasic)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l.uprisings),
            subtitle: Text(l.uprisingsHint),
            value: config.uprisings,
            onChanged: (on) => onChanged(config.copyWith(uprisings: on)),
          ),
        if (!config.rules.isBasic && config.players > 2)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l.pacts),
            subtitle: Text(l.pactsHint),
            value: config.pacts,
            onChanged: (on) => onChanged(config.copyWith(pacts: on)),
          ),
      ],
    );
  }
}

/// Who plays with which colour.
class Place extends StatelessWidget {
  const Place({super.key, required this.player, required this.child});

  final int player;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 48,
    child: Row(
      children: [
        Icon(Icons.circle, size: 14, color: markOf(context, player)),
        const SizedBox(width: 12),
        Expanded(child: child),
      ],
    ),
  );
}

class Choice<T> extends StatelessWidget {
  const Choice({
    super.key,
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
