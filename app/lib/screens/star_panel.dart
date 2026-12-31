import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:wrs_core/wrs_core.dart';

import '../l10n/app_localizations.dart';
import '../session/game_session.dart';
import '../texts.dart';
import '../theme.dart';

/// What can be known and done about the selected star.
class StarPanel extends StatelessWidget {
  const StarPanel({
    super.key,
    required this.session,
    required this.selected,
    required this.target,
    required this.mouse,
    required this.onSelect,
    required this.onCancel,
    required this.onSent,
  });

  final GameSession session;
  final int? selected, target;

  /// Whether to explain the mouse instead of touch.
  final bool mouse;
  final void Function(int star) onSelect;

  /// Gives up the target.
  final VoidCallback onCancel;
  final VoidCallback onSent;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final view = session.view;
    final star = view.stars[selected], to = view.stars[target];
    if (star == null) {
      return session.isOver ? const SizedBox.shrink() : Text(l.tapStar);
    }
    if (to != null) {
      return SendForm(
        // A new form for every way, and if ships were taken back.
        key: ValueKey((star.id, to.id, star.force!.total)),
        view: view,
        from: star,
        to: to,
        onSelect: () => onSelect(to.id),
        onCancel: onCancel,
        onSend: (force) {
          session.give(SendFleet(star.id, to.id, force));
          onSent();
        },
      );
    }
    final own = star.owner == view.player && !session.isOver;
    final sent = [
      for (final c in session.commands)
        if (c is SendFleet && c.from == star.id) c,
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StarTitle(star: star, view: view),
        if (own) ...[
          const SizedBox(height: 8),
          _ProductionChoice(session: session, star: star),
          const SizedBox(height: 8),
          for (final c in sent)
            Row(
              children: [
                Expanded(
                  child: Text(
                    l.arrivesIn(
                      l.shipsN(c.force.total),
                      view.stars[c.to]!.name,
                      star.travelTo(view.stars[c.to]!),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => session.takeBack(c),
                  child: Text(l.takeBack),
                ),
              ],
            ),
          if (!star.force!.isEmpty)
            Text(
              mouse ? l.clickTarget : l.tapTarget,
              style: Theme.of(context).textTheme.bodySmall,
            ),
        ],
      ],
    );
  }
}

class StarTitle extends StatelessWidget {
  const StarTitle({super.key, required this.star, required this.view});

  final StarView star;
  final PlayerView view;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.circle, size: 14, color: colorOf(star.owner)),
            const SizedBox(width: 8),
            Flexible(child: Text(star.name, style: text.titleMedium)),
            const SizedBox(width: 8),
            Text(l.player(star.owner, view.player), style: text.bodySmall),
          ],
        ),
        Text(
          [
            l.shipsAt(star, view.round),
            l.perRound(star.rate),
            if (!star.inSight) l.lastSeen,
          ].join(' · '),
        ),
      ],
    );
  }
}

/// What the mouse shows about a star without a click. With a finger the same
/// is in the panel after a tap.
class StarHint extends StatelessWidget {
  const StarHint({
    super.key,
    required this.star,
    required this.view,
    this.from,
  });

  final StarView star;
  final PlayerView view;

  /// The selected star.
  final StarView? from;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final from = this.from;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StarTitle(star: star, view: view),
            if (star.production == Production.upgrade)
              Text(l.upgradeLeft(star.rate + 1, star.rate - star.progress)),
            if (from != null && from.owner == view.player)
              Text(
                '${l.fromTo(from.name, star.name)} · '
                '${l.travel(from.travelTo(star))}',
              ),
          ],
        ),
      ),
    );
  }
}

class _ProductionChoice extends StatelessWidget {
  const _ProductionChoice({required this.session, required this.star});

  final GameSession session;
  final StarView star;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final full = star.rate >= Rules.maxRate;
    return Wrap(
      spacing: 12,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SegmentedButton<Production>(
          segments: [
            ButtonSegment(
              value: Production.fighters,
              icon: const Icon(Icons.rocket_launch),
              label: Text(l.buildShips),
            ),
            ButtonSegment(
              value: Production.upgrade,
              icon: const Icon(Icons.trending_up),
              label: Text(l.upgrade),
              enabled: !full,
            ),
          ],
          selected: {star.production!},
          onSelectionChanged: (choice) =>
              session.give(SetProduction(star.id, choice.single)),
        ),
        if (full)
          Text(l.fullyUpgraded)
        else if (star.production == Production.upgrade)
          Text(l.upgradeLeft(star.rate + 1, star.rate - star.progress)),
      ],
    );
  }
}

/// Chooses how many ships go from one star to another.
class SendForm extends StatefulWidget {
  const SendForm({
    super.key,
    required this.view,
    required this.from,
    required this.to,
    required this.onSelect,
    required this.onCancel,
    required this.onSend,
  });

  final PlayerView view;
  final StarView from, to;
  final VoidCallback onSelect, onCancel;
  final void Function(Force force) onSend;

  @override
  State<SendForm> createState() => _SendFormState();
}

class _SendFormState extends State<SendForm> {
  late final int _max = widget.from.force!.total;
  late int _ships = _max;

  String? _chance(AppLocalizations l) {
    final to = widget.to;
    if (to.owner == widget.view.player) return null;
    final force = Force(fighters: _ships);
    if (to.force case final known?) {
      return l.chance(winChance(force, known), l.shipsN(known.total));
    }
    if (to.owner != null) return null;
    int against(int times) =>
        winChance(force, Force(fighters: to.rate * times));
    return l.chanceRange(
      against(Rules.neutralShipsHigh),
      against(Rules.neutralShipsLow),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    void choose(int ships) => setState(() => _ships = ships.clamp(1, _max));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: StarTitle(star: widget.to, view: widget.view),
            ),
            IconButton(
              tooltip: l.showStar(widget.to.name),
              onPressed: widget.onSelect,
              icon: const Icon(Icons.ads_click),
            ),
            IconButton(
              tooltip: l.cancel,
              onPressed: widget.onCancel,
              icon: const Icon(Icons.close),
            ),
          ],
        ),
        Text(
          [
            l.fromTo(widget.from.name, widget.to.name),
            l.travel(widget.from.travelTo(widget.to)),
          ].join(' · '),
        ),
        if (_chance(l) case final chance?) Text(chance),
        Row(
          children: [
            IconButton(
              onPressed: _ships > 1 ? () => choose(_ships - 1) : null,
              icon: const Icon(Icons.remove),
            ),
            Expanded(
              child: Slider(
                min: math.min(1, _max - 1).toDouble(),
                max: _max.toDouble(),
                value: _ships.toDouble(),
                onChanged: (v) => choose(v.round()),
              ),
            ),
            IconButton(
              onPressed: _ships < _max ? () => choose(_ships + 1) : null,
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            FilledButton.icon(
              onPressed: () => widget.onSend(Force(fighters: _ships)),
              icon: const Icon(Icons.send),
              label: Text('${l.send}: $_ships'),
            ),
            OutlinedButton(
              onPressed: () => choose(_max ~/ 2),
              child: Text(l.half),
            ),
            OutlinedButton(onPressed: () => choose(_max), child: Text(l.all)),
          ],
        ),
      ],
    );
  }
}
