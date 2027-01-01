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
    final view = session.view, players = session.players;
    final star = view.stars[selected], to = view.stars[target];
    if (star == null) {
      return session.isOver ? const SizedBox.shrink() : Text(l.tapStar);
    }
    if (to != null) {
      return SendForm(
        // A new form for every way, and if ships were taken back.
        key: ValueKey((star.id, to.id, star.force!)),
        view: view,
        players: players,
        from: star,
        to: to,
        onSelect: () => onSelect(to.id),
        onCancel: onCancel,
        onSend: (force) {
          session.give(SendFleet(star.id, to.id, force));
          onSent();
        },
        onTransfer: (keep) {
          session.give(SetTransfer(star.id, Transfer(to.id, keep: keep)));
          onSent();
        },
      );
    }
    final own = star.owner == view.player && session.canPlan;
    final sent = [
      for (final c in session.commands)
        if (c is SendFleet && c.from == star.id) c,
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StarTitle(star: star, view: view, players: players),
        if (own) ...[
          const SizedBox(height: 8),
          _ProductionChoice(session: session, star: star),
          const SizedBox(height: 8),
          if (star.transfer case final t?)
            Row(
              children: [
                Expanded(
                  child: Text(
                    view.stars[t.to]!.owner == view.player
                        ? l.transferTo(
                            view.stars[t.to]!.name,
                            l.fightersN(t.keep),
                          )
                        : l.transferPaused(view.stars[t.to]!.name),
                  ),
                ),
                TextButton(
                  onPressed: () => session.give(SetTransfer(star.id, null)),
                  child: Text(l.stop),
                ),
              ],
            ),
          for (final c in sent)
            Row(
              children: [
                Expanded(
                  child: Text(
                    l.arrivesIn(
                      l.forceText(c.force),
                      view.stars[c.to]!.name,
                      star.travelTo(view.stars[c.to]!, c.force),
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
  const StarTitle({
    super.key,
    required this.star,
    required this.view,
    required this.players,
  });

  final StarView star;
  final PlayerView view;
  final Players players;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.circle, size: 14, color: markOf(context, star.owner)),
            const SizedBox(width: 8),
            Flexible(child: Text(star.name, style: text.titleMedium)),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                [
                  l.player(star.owner, players),
                  if (star.owner != null && star.owner == view.partner)
                    l.partner,
                ].join(' · '),
                style: text.bodySmall,
              ),
            ),
          ],
        ),
        Text(
          [
            l.shipsAt(star, view.round),
            ?l.batteriesAt(star),
            l.perRound(star.rate),
            if (!star.inSight) l.lastSeen,
          ].join(' · '),
        ),
        if (star.unrest > 0)
          Text(
            // Never shown as nothing.
            l.unrest(((star.unrest + 9) ~/ 10).clamp(1, 100)),
            style: TextStyle(color: warningOf(context)),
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
    required this.players,
    this.from,
  });

  final StarView star;
  final PlayerView view;
  final Players players;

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
            StarTitle(star: star, view: view, players: players),
            if (star.production != null) Text(l.workOf(star)),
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
    final rules = session.view.config.rules;
    ButtonSegment<Production> choice(
      Production production,
      String name, {
      bool enabled = true,
    }) => ButtonSegment(
      value: production,
      // All four have to fit side by side on a phone.
      label: Text(name, softWrap: false, overflow: TextOverflow.fade),
      enabled: enabled,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SegmentedButton<Production>(
          showSelectedIcon: false,
          style: const ButtonStyle(
            padding: WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: 10),
            ),
          ),
          segments: [
            choice(Production.fighters, l.fighters),
            if (Production.bombers.isIn(rules))
              choice(Production.bombers, l.bombers),
            choice(
              Production.upgrade,
              l.upgrade,
              enabled: star.rate < Rules.maxRate,
            ),
            if (Production.battery.isIn(rules))
              choice(
                Production.battery,
                l.battery,
                enabled: star.batteries < Rules.maxBatteries,
              ),
          ],
          selected: {star.production!},
          onSelectionChanged: (choice) =>
              session.give(SetProduction(star.id, choice.single)),
        ),
        const SizedBox(height: 4),
        Text(l.workOf(star)),
      ],
    );
  }
}

/// Chooses how many ships go from one star to another.
class SendForm extends StatefulWidget {
  const SendForm({
    super.key,
    required this.view,
    required this.players,
    required this.from,
    required this.to,
    required this.onSelect,
    required this.onCancel,
    required this.onSend,
    required this.onTransfer,
  });

  final PlayerView view;
  final Players players;
  final StarView from, to;
  final VoidCallback onSelect, onCancel;
  final void Function(Force force) onSend;

  /// Sends all but [keep] fighters in every round.
  final void Function(int keep) onTransfer;

  @override
  State<SendForm> createState() => _SendFormState();
}

class _SendFormState extends State<SendForm> {
  late final Force _most = widget.from.force!;
  late Force _ships = _most;

  bool get _isGift =>
      widget.to.owner != null && widget.to.owner == widget.view.partner;

  String? _chance(AppLocalizations l, int morale) {
    final to = widget.to;
    if (to.owner == widget.view.player || _isGift) return null;
    int against(Force defenders) => winChance(
      _ships,
      defenders,
      batteries: to.batteries,
      morale: morale,
      defense: widget.view.config.balance.defense,
    );
    if (to.force case final known?) {
      return l.chance(against(known), l.forceText(known));
    }
    if (to.owner != null) return null;
    Force guess(int times) => Force(fighters: to.rate * times);
    return l.chanceRange(
      against(guess(Rules.neutralShipsHigh)),
      against(guess(Rules.neutralShipsLow)),
    );
  }

  void _choose(Force ships) => setState(() => _ships = ships);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final rounds = widget.from.travelTo(widget.to, _ships);
    final own = widget.to.owner == widget.view.player;
    final keep = _most.fighters - _ships.fighters;
    final morale = _ships.fighters > 0 && !own && !_isGift
        ? widget.view.config.rules.moraleAfter(rounds)
        : 100;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: StarTitle(
                star: widget.to,
                view: widget.view,
                players: widget.players,
              ),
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
            l.travel(rounds),
          ].join(' · '),
        ),
        if ([?_chance(l, morale), if (morale < 100) l.tired(morale)]
            case final notes when notes.isNotEmpty)
          Text(notes.join(' · ')),
        const SizedBox(height: 4),
        // Above the sliders, so that it is never out of sight on a phone.
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            FilledButton.icon(
              onPressed: _ships.isEmpty ? null : () => widget.onSend(_ships),
              icon: Icon(_isGift ? Icons.card_giftcard : Icons.send),
              label: Text(
                '${_isGift ? l.give : l.send}: ${shipsShort(_ships)}',
              ),
            ),
            OutlinedButton(
              onPressed: () {
                final half = Force(
                  fighters: _most.fighters ~/ 2,
                  bombers: _most.bombers ~/ 2,
                );
                _choose(half.isEmpty ? _most : half);
              },
              child: Text(l.half),
            ),
            OutlinedButton(onPressed: () => _choose(_most), child: Text(l.all)),
            if (own)
              OutlinedButton.icon(
                onPressed: () => widget.onTransfer(keep),
                icon: const Icon(Icons.repeat),
                label: Text(l.everyRound),
              ),
          ],
        ),
        if (_most.fighters > 0)
          _Amount(
            name: _most.bombers > 0 ? l.fighters : null,
            most: _most.fighters,
            chosen: _ships.fighters,
            onChanged: (n) =>
                _choose(Force(fighters: n, bombers: _ships.bombers)),
          ),
        if (_most.bombers > 0)
          _Amount(
            name: l.bombers,
            most: _most.bombers,
            chosen: _ships.bombers,
            onChanged: (n) =>
                _choose(Force(fighters: _ships.fighters, bombers: n)),
          ),
        if (own)
          Text(
            l.everyRoundHint(l.fightersN(keep)),
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
    );
  }
}

/// One kind of ship: a slider with a button at each end.
class _Amount extends StatelessWidget {
  const _Amount({
    required this.most,
    required this.chosen,
    required this.onChanged,
    this.name,
  });

  /// Only needed if there is more than one kind.
  final String? name;
  final int most, chosen;
  final void Function(int) onChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      if (name case final name?)
        SizedBox(width: 92, child: Text('$name: $chosen')),
      IconButton(
        onPressed: chosen > 0 ? () => onChanged(chosen - 1) : null,
        icon: const Icon(Icons.remove),
      ),
      Expanded(
        child: Slider(
          max: most.toDouble(),
          value: chosen.toDouble(),
          onChanged: (v) => onChanged(v.round()),
        ),
      ),
      IconButton(
        onPressed: chosen < most ? () => onChanged(chosen + 1) : null,
        icon: const Icon(Icons.add),
      ),
    ],
  );
}
