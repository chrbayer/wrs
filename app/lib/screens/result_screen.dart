import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:turn_frame_app/turn_frame_app.dart';
import 'package:wrs_core/wrs_core.dart';

import '../l10n/app_localizations.dart';
import '../session/campaign.dart';
import '../session/career.dart';
import '../session/game_session.dart';
import '../session/training.dart';
import '../texts.dart';
import '../theme.dart';
import 'campaign_screen.dart' show missionTasksOf;
import 'scenery.dart';

/// What the player wants after a game. The map is shown if it is nothing.
enum AfterGame { leave, again, next }

/// How a game has ended, and everything that was counted in it.
class ResultScreen extends StatelessWidget {
  const ResultScreen({super.key, required this.session, required this.medals});

  final GameSession session;

  /// Won with this game.
  final List<Medal> medals;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context), f = FrameLocalizations.of(context);
    final view = session.view, players = session.players;
    final exercise = switch (session) {
      LocalSession(:final training?) => training.exercise,
      _ => null,
    };
    final run = switch (session) {
      LocalSession(:final mission) => mission,
      _ => null,
    };
    final isFree = exercise == null && run == null;
    final won = session.isWon;
    // With several humans at one device it is nobody's defeat alone.
    final shared = !players.isMe(view.player);
    final rates = _graphs(context, l, (t) => t.rate);
    final turn = _turningPoint(view);
    void end(AfterGame after) => Navigator.pop(context, after);
    final again = (Icons.replay, l.playAgain, () => end(AfterGame.again));
    final leave = (
      isFree ? Icons.home_outlined : Icons.list,
      exercise != null
          ? l.toTraining
          : run != null
          ? l.toCampaign
          : l.backToMenu,
      () => end(AfterGame.leave),
    );
    return ResultPage(
      picture: EndPicture(
        won: won || shared,
        winner: colorOf(won ? view.player : view.winner ?? _other(view)),
        loser: colorOf(view.player),
      ),
      title: run != null
          ? (won ? l.missionWon : l.missionFailed)
          : exercise != null
          ? (won ? l.exerciseWon : l.exerciseLost)
          : shared
          ? l.gameOver
          : won
          ? l.victory
          : l.defeat,
      text: run != null
          ? _missionText(l, run)
          : exercise != null
          ? _exerciseText(l, exercise)
          : shared && view.winner != null || !won && view.winner != null
          ? l.wonBy(l.player(view.winner, players), view.round)
          : won
          ? l.youWon(view.round)
          : l.lostIn(view.round),
      actions: [
        if (isFree) ...[
          if (session is LocalSession) again,
        ] else if (!won)
          again
        else if (run?.mission.next != null)
          (Icons.arrow_forward, l.missionNext, () => end(AfterGame.next))
        else if (exercise?.next != null)
          (Icons.arrow_forward, l.exerciseNext, () => end(AfterGame.next)),
        leave,
      ],
      links: [
        (l.viewMap, () => Navigator.pop(context)),
        if (view.review != null)
          (f.statistics, () => unawaited(_openStats(context))),
        if (!isFree && won) (l.exerciseAgain, () => end(AfterGame.again)),
      ],
      children: [
        if (run != null && won)
          MissionTasks(missionTasksOf(l, run, session.view)),
        if (medals.isNotEmpty)
          NewAwards([for (final m in medals) l.award(m, m.goal)]),
        if (isFree && rates.any((g) => g.values.length > 2))
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              Text(
                turn == null
                    ? l.productionByRound
                    : l.turningPoint(turn, l.player(view.winner, players)),
              ),
              CurveChart(rates, label: l.productionByRound, mark: turn),
            ],
          ),
      ],
    );
  }

  /// Somebody else for the picture, if nobody has won yet.
  static int _other(PlayerView view) => [
    for (var p = 0; p < view.config.players; p++)
      if (p != view.player) p,
  ].firstWhere((p) => view.alive[p], orElse: () => view.player);

  String _missionText(AppLocalizations l, MissionRun run) {
    final view = session.view;
    if (session.isWon) return l.missionAfter(run.mission);
    if (!view.alive[view.player]) return l.exerciseLostHint;
    return switch (run.goal) {
      Hold(:final stars) => l.missionFallen(run.mission.map[stars.first].name),
      _ => l.missionLate,
    };
  }

  String _exerciseText(AppLocalizations l, Exercise exercise) => session.isWon
      ? l.exerciseLearned(exercise)
      : exercise.goal.isLost(session.view) &&
            session.view.alive[session.view.player]
      ? l.exerciseLostPartner
      : l.exerciseLostHint;

  List<Graph> _graphs(
    BuildContext context,
    AppLocalizations l,
    int Function(Tally) what,
  ) => [
    for (final MapEntry(:key, :value)
        in (session.view.review?.history ?? const <int, List<Tally>>{}).entries)
      Graph(l.player(key, session.players), markOf(context, key), [
        for (final t in value) what(t),
      ]),
  ];

  /// The round since which the winner has always produced the most, unless it
  /// was so from the beginning.
  static int? _turningPoint(PlayerView view) {
    final history = view.review?.history, winner = view.winner;
    final own = history?[winner];
    if (history == null || own == null) return null;
    bool leads(int i) => history.entries.every(
      (e) => e.key == winner || e.value[i].rate < own[i].rate,
    );
    var first = own.length;
    while (first > 0 && leads(first - 1)) {
      first--;
    }
    // Counted from 1. In the first round all are equal.
    return first < 2 || first >= own.length ? null : first + 1;
  }

  Future<void> _openStats(BuildContext context) {
    final l = AppLocalizations.of(context);
    final view = session.view, config = view.config;
    final review = view.review!;
    return Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => StatsPage(
          charts: [
            (l.production, _graphs(context, l, (t) => t.rate)),
            (l.stars, _graphs(context, l, (t) => t.stars)),
            (l.ships, _graphs(context, l, (t) => t.ships)),
          ],
          first: review.deeds.keys.toList().indexOf(view.player),
          players: [
            for (final MapEntry(:key, value: d) in review.deeds.entries)
              (
                name: l.player(key, session.players),
                color: markOf(context, key),
                groups: [
                  (
                    title: l.stars,
                    lines: [
                      (l.statTaken, '${d.taken}'),
                      (l.statLost, '${d.lost}'),
                      if (!config.rules.isBasic)
                        (l.statFortresses, '${d.fortresses}'),
                      if (config.pacts && config.players > 2)
                        (l.statTogether, '${d.together}'),
                      if (config.uprisings) (l.statCalmed, '${d.calmed}'),
                    ],
                  ),
                  (
                    title: l.statBattles,
                    lines: [
                      (l.statAttacksWon, '${d.attacksWon}'),
                      (l.statAttacksLost, '${d.attacksLost}'),
                      (l.statDefencesWon, '${d.defencesWon}'),
                      (l.statDefencesLost, '${d.defencesLost}'),
                    ],
                  ),
                  (
                    title: l.ships,
                    lines: [
                      (l.statBuilt, '${d.built}'),
                      (l.statShipsLost, '${d.shipsLost}'),
                      (l.statDestroyed, '${d.destroyed}'),
                    ],
                  ),
                ],
              ),
          ],
          note: review.deeds.length < config.players ? l.statsOwnOnly : null,
        ),
      ),
    );
  }
}
