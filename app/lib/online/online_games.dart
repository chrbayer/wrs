import 'package:material_ui/material_ui.dart';
import 'package:turn_frame_app/turn_frame_app.dart' as frame;
import 'package:turn_frame_app/turn_frame_app.dart' show OnlineEntry, OnlineWay;
import 'package:wrs_protocol/client.dart';

import '../l10n/app_localizations.dart';
import '../screens/manual_screen.dart';
import '../texts.dart';
import 'create_screen.dart';
import 'join_screen.dart';
import 'online_game_screen.dart';
import 'online_store.dart';
import 'open_games_screen.dart';

/// The start page from the online games that wait for the player down to the
/// other online games, with [menu] in between.
class OnlineGames extends StatelessWidget {
  const OnlineGames({
    super.key,
    required this.store,
    required this.menu,
    required this.onReturn,
  });

  final OnlineStore store;
  final frame.PlayMenu menu;
  final VoidCallback onReturn;

  @override
  Widget build(BuildContext context) => frame.OnlineGames<GameInfo, ServerApi>(
    store: store,
    ask: (api, tickets) => api.status(tickets),
    describe: _describe,
    game: (ticket) => OnlineGameScreen(ticket: ticket, store: store),
    ways: (context) => _ways(context, store),
    menu: menu,
    onReturn: onReturn,
  );

  static OnlineEntry _describe(BuildContext context, GameInfo info) {
    final l = AppLocalizations.of(context);
    return OnlineEntry(
      names: [
        for (final s in info.seats)
          if (s.kind == SeatKind.human) s.name,
      ],
      needsMe: info.needsMe,
      isOver: info.status == GameStatus.finished,
      status: switch (info.status) {
        GameStatus.lobby => l.statusLobby,
        GameStatus.finished => l.finished,
        GameStatus.running => [
          if (info.isOut)
            l.isOut
          else if (info.me.away)
            l.computerForYou
          else if (info.needsMe)
            l.statusYourTurn
          else
            l.statusWaiting,
          l.roundN(info.round),
          if (info.remainingSeconds case final s?)
            l.timeLeft(Duration(seconds: s)),
        ].join(' · '),
      },
    );
  }

  static Widget _ways(BuildContext context, OnlineStore store) {
    final l = AppLocalizations.of(context);
    return frame.OnlineWays(
      store: store,
      actions: [
        frame.ManualButton(
          onPressed: () => ManualScreen.open(context, chapter: Chapter.online),
        ),
      ],
      ways: [
        OnlineWay(
          Icons.add,
          l.createOnline,
          l.createOnlineHint,
          (show) => show(CreateScreen(store: store)),
        ),
        OnlineWay(
          Icons.groups_outlined,
          l.openGames,
          l.openGamesHint,
          (show) => show(OpenGamesScreen(store: store)),
        ),
        OnlineWay(
          Icons.login,
          l.joinOnline,
          l.joinOnlineHint,
          (show) => show(JoinScreen(store: store)),
        ),
      ],
    );
  }
}
