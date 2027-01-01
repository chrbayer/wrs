import 'package:material_ui/material_ui.dart';
import 'package:wrs_core/wrs_core.dart';

import '../l10n/app_localizations.dart';
import '../session/game_session.dart';
import '../texts.dart';
import '../theme.dart';

/// Pacts with the other players: offer, accept, turn down, give notice.
class PactSheet extends StatefulWidget {
  const PactSheet({super.key, required this.session});

  final GameSession session;

  @override
  State<PactSheet> createState() => _PactSheetState();
}

class _PactSheetState extends State<PactSheet> {
  bool _vision = true;

  /// What has been said to [other] in this round and can be taken back.
  Command? _said(int other) => widget.session.commands
      .where(
        (c) => switch (c) {
          OfferPact(:final to) => to == other,
          RevokeOffer(other: final o) => o == other,
          EndPact() => widget.session.view.partner == other,
          _ => false,
        },
      )
      .firstOrNull;

  Widget _row(AppLocalizations l, int other) {
    final session = widget.session;
    final view = session.view;
    Offer? offer({required bool mine}) =>
        view.offers.where((o) => (mine ? o.to : o.from) == other).firstOrNull;
    final theirs = offer(mine: false), ours = offer(mine: true);
    final said = _said(other), pact = view.pact;
    Widget button(String text, Command command) => OutlinedButton(
      onPressed: session.canPlan ? () => session.give(command) : null,
      child: Text(text),
    );

    final (text, buttons) = switch (said) {
      _ when !view.alive[other] => (l.isOut, <Widget>[]),
      _? => (
        switch (said) {
          OfferPact() => theirs == null ? l.offerGoesOut : l.offerAccepted,
          RevokeOffer() => l.offerRevoked,
          _ => l.pactEndsIn(pact!.ends!),
        },
        [
          OutlinedButton(
            onPressed: session.canPlan ? () => session.takeBack(said) : null,
            child: Text(l.takeBack),
          ),
        ],
      ),
      null when view.partner == other => (
        [
          pact!.vision ? l.pactWithSight : l.pactWithoutSight,
          if (pact.ends case final ends?) l.pactEndsIn(ends),
        ].join('\n'),
        [if (pact.ends == null) button(l.endPact, const EndPact())],
      ),
      null when theirs != null => (
        [
          theirs.vision ? l.offersWithSight : l.offersWithoutSight,
          if (pact != null) l.onePactOnly,
        ].join('\n'),
        [
          if (pact == null) button(l.accept, OfferPact(other, vision: _vision)),
          button(l.turnDown, RevokeOffer(other)),
        ],
      ),
      null when ours != null => (
        l.offerUntil(ours.until),
        [button(l.revoke, RevokeOffer(other))],
      ),
      null => (
        '',
        [
          if (view.check(OfferPact(other, vision: _vision)) == null)
            button(l.offerPact, OfferPact(other, vision: _vision)),
        ],
      ),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 4, right: 12),
            child: Icon(Icons.circle, size: 14, color: markOf(context, other)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.player(other, session.players),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (text.isNotEmpty) Text(text),
                if (buttons.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Wrap(spacing: 8, runSpacing: 4, children: buttons),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return SafeArea(
      child: ListenableBuilder(
        listenable: widget.session,
        builder: (context, _) {
          final view = widget.session.view;
          return ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: 12),
            children: [
              ListTile(
                title: Text(
                  l.pacts,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                trailing: IconButton(
                  tooltip: l.close,
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(l.pactsExplained(Rules.noticeRounds)),
              ),
              if (view.pact == null)
                SwitchListTile(
                  title: Text(l.shareSight),
                  subtitle: Text(l.shareSightHint),
                  value: _vision,
                  onChanged: (on) => setState(() => _vision = on),
                ),
              for (var p = 0; p < view.alive.length; p++)
                if (p != view.player) _row(l, p),
            ],
          );
        },
      ),
    );
  }
}
