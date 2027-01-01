import 'dart:async';
import 'dart:math' show Random;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:turn_frame_app/turn_frame_app.dart'
    show FrameLocalizations, HintCard;
import 'package:wrs_core/wrs_core.dart';

import '../l10n/app_localizations.dart';
import '../map/camera.dart';
import '../map/map_view.dart';
import '../online/online_bar.dart';
import '../online/online_session.dart';
import '../online/players_sheet.dart';
import '../session/campaign.dart';
import '../session/career.dart';
import '../session/game_session.dart';
import '../session/lessons.dart';
import '../session/save_store.dart';
import '../session/training.dart';
import '../settings.dart';
import '../sound/sounds.dart';
import '../sound/soundscape.dart';
import '../texts.dart';
import '../theme.dart';
import 'campaign_screen.dart' show MissionOrders;
import 'manual_screen.dart';
import 'pact_sheet.dart';
import 'report_sheet.dart';
import 'result_screen.dart';
import 'star_panel.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.session, required this.store});

  final GameSession session;
  final SaveStore store;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  final _camera = MapCamera();
  int? _selected, _target;

  /// The round on the screen. That of an online game changes by itself.
  late int _round = _session.view.round;

  /// Pages and sheets over the map, and whether there is something to tell
  /// once they are closed.
  int _covers = 0;
  bool _news = false;

  /// How the game stood when the player was told about its end.
  Object? _toldEnd;

  /// What the end of this game has brought, and whether it is on screen.
  List<Medal> _medals = const [];
  bool _ending = false;

  /// What the player used last; the hints depend on it.
  bool _mouse = switch (defaultTargetPlatform) {
    TargetPlatform.android ||
    TargetPlatform.iOS ||
    TargetPlatform.fuchsia => false,
    _ => true,
  };

  GameSession get _session => widget.session;
  GameSounds get _sounds => widget.store.sounds;

  /// What was ordered when it was last looked at, by whom and when.
  late ({int round, int player, List<Command> commands}) _heard;

  ({int round, int player, List<Command> commands}) get _orders => (
    round: _session.view.round,
    player: _session.view.player,
    commands: _session.commands,
  );

  /// Null for games on this device.
  OnlineSession? get _online => switch (_session) {
    final OnlineSession s => s,
    _ => null,
  };

  /// Null for all other games.
  Training? get _training => switch (_session) {
    LocalSession(:final training) => training,
    _ => null,
  };

  /// Null outside of the campaign.
  MissionRun? get _mission => switch (_session) {
    LocalSession(:final mission) => mission,
    _ => null,
  };

  /// Of an exercise or a mission.
  Goal? get _goal => _training?.exercise.goal ?? _mission?.goal;

  @override
  void initState() {
    super.initState();
    _heard = _orders;
    _camera.frame(_session.view.stars.values);
    _session.addListener(_changed);
    unawaited(_save());
    widget.store.settings.addListener(_applySettings);
    _applySettings();
    _sounds.music.enterMap(this);
    _camera.addListener(_listen);
    // What has happened while the player was not there.
    if (_online case final online? when !online.isReady) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _tellNews());
    }
  }

  @override
  void dispose() {
    _camera.removeListener(_listen);
    _sounds.music.leaveMap(this);
    widget.store.settings.removeListener(_applySettings);
    _session.removeListener(_changed);
    // The other one also belongs to the page before the start.
    if (_online == null) _session.dispose();
    _camera.dispose();
    super.dispose();
  }

  /// The sounds of what the map shows right now.
  void _listen() {
    if (!mounted) return;
    _sounds.music.showScene(
      this,
      _session.waits || _ending
          ? const {}
          : soundscape(_session.view, _camera, selected: _selected),
    );
  }

  /// Lets new orders be heard, and those taken back.
  void _hearOrders() {
    final before = _heard, now = _heard = _orders;
    if (before.round != now.round || before.player != now.player) return;
    final added = now.commands.where((c) => !before.commands.contains(c));
    if (added.isNotEmpty) {
      _sounds.playCommand(added.last);
    } else if (now.commands.length < before.commands.length) {
      _sounds.play(Sound.undo);
    }
  }

  void _changed() {
    setState(() {});
    _hearOrders();
    unawaited(_save());
    if (_online == null || _session.view.round == _round) return;
    _round = _session.view.round;
    _target = null;
    if (!_session.view.stars.containsKey(_selected)) _selected = null;
    _tellNews();
  }

  /// Shows what a new round has brought, but never over something the player
  /// is just reading.
  void _tellNews() {
    if (!mounted) return;
    _news = _covers > 0;
    if (_news) return;
    if (!_session.isOver) _sounds.playReport(_session.report, _session.view);
    if (_session.isOver) {
      final end = (
        _session.view.winner,
        _session.view.alive[_session.view.player],
      );
      if (_toldEnd == end) return;
      _toldEnd = end;
      unawaited(_showEnd());
    } else if (_session.report.isNotEmpty ||
        (_online?.notices.isNotEmpty ?? false)) {
      unawaited(_showReport());
    }
  }

  /// Waits until a page or sheet over the map has been closed.
  Future<T?> _over<T>(Future<T?> page) async {
    _covers++;
    final result = await page;
    _covers--;
    if (_news) _tellNews();
    return result;
  }

  Future<void> _save() async {
    final session = _session;
    if (session is! LocalSession) return;
    try {
      await widget.store.save(session);
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).saveFailed)),
      );
    }
  }

  /// The selected star, if ships can be sent from there.
  StarView? get _source {
    final star = _session.view.stars[_selected];
    return star != null &&
            star.owner == _session.view.player &&
            !star.force!.isEmpty &&
            _session.canPlan
        ? star
        : null;
  }

  /// The left mouse button only selects and the right one only sends. A finger
  /// does both: with an own star selected, another one becomes the target.
  void _tap(int? star, MapButton button) {
    if (star == null) {
      if (_target != null || button != MapButton.right) _giveUp();
    } else if (button == MapButton.left) {
      _select(star == _selected ? null : star);
    } else if (_source != null && star != _selected) {
      _sounds.play(Sound.select);
      setState(() => _target = star == _target ? null : star);
    } else if (button == MapButton.touch) {
      _select(star == _selected ? null : star);
    }
  }

  /// The first tap has already been handled by [_tap].
  void _doubleTap(int? star, MapButton button) {
    if (star == null) {
      if (button != MapButton.right) {
        _camera.frame(_session.view.stars.values);
      }
      return;
    }
    final from = _source;
    if (button != MapButton.left && from != null && star != from.id) {
      _session.give(SendFleet(from.id, star, from.force!));
      setState(() => _target = null);
    } else if (button != MapButton.right) {
      _select(star);
    }
  }

  /// Gives up the target first and then the selection. Returns false if there
  /// was neither.
  bool _giveUp() {
    if (_target == null && _selected == null) return false;
    setState(() {
      if (_target == null) _selected = null;
      _target = null;
    });
    return true;
  }

  void _pointer({required bool mouse}) {
    if (mouse != _mouse) setState(() => _mouse = mouse);
  }

  void _applySettings() {
    final on = widget.store.settings[Toggles.overview];
    if (on != _camera.overview) _camera.overview = on;
  }

  void _select(int? star) {
    if (star != null && star != _selected) _sounds.play(Sound.select);
    setState(() {
      _selected = star;
      _target = null;
    });
  }

  Future<void> _endRound() async {
    if (!_session.canPlan) return;
    _target = null;
    _sounds.play(Sound.round);
    await _session.endRound();
    // Online, the round goes on when the others have finished.
    if (!mounted || _online != null) return;
    if (_session.waits) {
      _select(null);
      return;
    }
    // The star may be lost.
    if (!_session.view.stars.containsKey(_selected)) _select(null);
    _tellNews();
  }

  /// The next player has taken the device.
  Future<void> _takeOver() async {
    _session.takeOverDevice();
    _camera.frame(_session.view.stars.values);
    _tellNews();
  }

  Future<void> _showReport() async {
    final star = await _over(
      showModalBottomSheet<int>(
        context: context,
        isScrollControlled: true,
        constraints: BoxConstraints(
          maxWidth: 640,
          maxHeight: MediaQuery.sizeOf(context).height * 0.6,
        ),
        builder: (_) => ReportSheet(
          view: _session.view,
          players: _session.players,
          events: _session.report,
          notices: _online?.notices ?? const [],
          round: _online == null ? _session.view.round - 1 : null,
        ),
      ),
    );
    if (star == null || !mounted) return;
    final place = _session.view.stars[star];
    if (place == null) return;
    _select(star);
    _camera.show(place.x, place.y);
  }

  Future<void> _showSheet(Widget sheet) => _over(
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      constraints: BoxConstraints(
        maxWidth: 640,
        maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      ),
      builder: (_) => sheet,
    ),
  );

  /// What the mission is about, and how it stands.
  Future<void> _showOrders(MissionRun run) => _over(
    showDialog<void>(
      context: context,
      builder: (context) => MissionOrders(run, _session.view),
    ),
  );

  Future<void> _showPacts() => _showSheet(PactSheet(session: _session));

  /// Tells how the game has ended. [news] is false if the player asks for it
  /// once more.
  Future<void> _showEnd({bool news = true}) async {
    if (news) {
      try {
        _medals = await widget.store.career.note(_session);
      } on Object catch (e) {
        // No reason not to tell how the game ended.
        debugPrint('Career: $e');
      }
      if (!mounted) return;
      _sounds.play(_endSound);
    }
    _ending = true;
    _listen();
    final after = await _over(
      Navigator.push<AfterGame>(
        context,
        MaterialPageRoute(
          builder: (_) => ResultScreen(session: _session, medals: _medals),
        ),
      ),
    );
    _ending = false;
    if (!mounted) return;
    switch ((after, _session)) {
      case (null, _):
        _listen();
      case (AfterGame.again, LocalSession(goal: null) && final local):
        final now = DateTime.now().microsecondsSinceEpoch;
        Navigator.pop(
          context,
          local.again(
            id: now.toRadixString(36),
            seed: Random().nextInt(1 << 32),
          ),
        );
      case (AfterGame.again || AfterGame.next, _) when _goal != null:
        Navigator.pop(context, after);
      default:
        Navigator.pop(context);
    }
  }

  /// At one device, somebody has won as long as it is not a computer.
  Sound get _endSound {
    final view = _session.view, players = _session.players;
    final winner = view.winner;
    final shared =
        !players.isMe(view.player) &&
        winner != null &&
        players.seats[winner] == Seat.human;
    return _session.isWon || shared ? Sound.victory : Sound.defeat;
  }

  /// What to say about an exercise now. Above the map always as high, so that
  /// it does not move.
  Widget _hint(AppLocalizations l, Training training, {required bool above}) {
    final lesson = _session.isOver
        ? null
        : training.lessonFor(
            Situation(
              _session.view,
              commands: _session.commands,
              report: _session.report,
              selected: _selected,
              target: _target,
            ),
          );
    return Padding(
      padding: above
          ? const EdgeInsets.fromLTRB(12, 0, 12, 8)
          : const EdgeInsets.only(bottom: 12),
      child: SizedBox(
        height: above
            ? MediaQuery.textScalerOf(context).scale(88).clamp(88, 160)
            : null,
        child: Center(
          heightFactor: above ? null : 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: lesson == null
                ? HintCard(
                    key: const ValueKey('task'),
                    l.exerciseTask(training.exercise),
                    icon: Icons.flag_outlined,
                  )
                : HintCard(
                    key: ValueKey(lesson),
                    l.lesson(lesson, mouse: _mouse),
                    onDone: () {
                      setState(() => training.known.add(lesson));
                      unawaited(_save());
                    },
                  ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    // Once the map has its size.
    WidgetsBinding.instance.addPostFrameCallback((_) => _listen());
    if (_session.waits) {
      return _Handover(session: _session, onReady: _takeOver);
    }
    final view = _session.view, online = _online;
    final panel = StarPanel(
      session: _session,
      selected: _selected,
      target: _target,
      mouse: _mouse,
      onSelect: _select,
      onCancel: () => setState(() => _target = null),
      onSent: () => setState(() => _target = null),
    );
    final map = MapView(
      view: view,
      camera: _camera,
      selected: _selected,
      target: _target,
      battles: {
        for (final e in _session.report)
          if (e is Battle) e.star,
      },
      goals: switch (_goal) {
        final Free goal => goal.left(view).toSet(),
        Hold(:final stars) => stars.toSet(),
        Topple(:final player) => {
          for (final s in view.stars.values)
            if (s.owner == player) s.id,
        },
        TakeStars(:final stars) => {
          for (final id in stars)
            if (view.stars[id]?.owner != view.player) id,
        },
        _ => const {},
      },
      onTap: _tap,
      onDoubleTap: _doubleTap,
      onHold: _select,
      onPointer: _pointer,
      // The panel already tells everything about these two.
      hint: (star) => star.id == _selected || star.id == _target
          ? null
          : StarHint(
              star: star,
              view: view,
              players: _session.players,
              from: view.stars[_selected],
            ),
    );
    final end = _session.isOver
        ? FilledButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              _training != null
                  ? l.toTraining
                  : _mission != null
                  ? l.toCampaign
                  : l.backToMenu,
            ),
          )
        : online != null && online.isReady
        ? online.me.away
              ? FilledButton(
                  onPressed: online.online ? online.takeOver : null,
                  child: Text(l.takeOver),
                )
              : OutlinedButton.icon(
                  onPressed: online.reopen,
                  icon: const Icon(Icons.undo),
                  label: Text(l.reopen),
                )
        : FilledButton.icon(
            onPressed: _endRound,
            icon: const Icon(Icons.skip_next),
            label: Text(l.endRound),
          );
    return CallbackShortcuts(
      bindings: {
        // Not repeated, or holding a key would leave or play on and on.
        const SingleActivator(
          LogicalKeyboardKey.escape,
          includeRepeats: false,
        ): () {
          if (!_giveUp()) unawaited(Navigator.maybePop(context));
        },
        const SingleActivator(LogicalKeyboardKey.keyE, includeRepeats: false):
            _endRound,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.roundN(view.round)),
                if (_training case final training?)
                  Text(
                    l.exerciseName(training.exercise),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                if (_mission case final run?)
                  Text(
                    l.missionName(run.mission),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                if (!_session.players.isMe(view.player))
                  Text(
                    l.player(view.player, _session.players),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
            actions: [
              if (view.config.pacts && view.config.players > 2)
                IconButton(
                  tooltip: l.pacts,
                  onPressed: _session.isOver ? null : _showPacts,
                  icon: Badge(
                    isLabelVisible: view.offers.any((o) => o.to == view.player),
                    child: const Icon(Icons.handshake_outlined),
                  ),
                ),
              if (_session.isOver)
                IconButton(
                  tooltip: l.result,
                  onPressed: () => _showEnd(news: false),
                  icon: const Icon(Icons.emoji_events_outlined),
                ),
              IconButton(
                tooltip: l.report,
                onPressed: _showReport,
                icon: const Icon(Icons.article_outlined),
              ),
              IconButton(
                tooltip: l.showAll,
                onPressed: _camera.showMap,
                icon: const Icon(Icons.zoom_out_map),
              ),
              PopupMenuButton<void>(
                itemBuilder: (_) => [
                  if (_mission case final run?)
                    PopupMenuItem(
                      onTap: () => _showOrders(run),
                      child: Text(l.missionOrders),
                    ),
                  PopupMenuItem(
                    onTap: () => _over(
                      ManualScreen.open(
                        context,
                        config: _session.view.config,
                        music: _sounds.music,
                      ),
                    ),
                    child: Text(FrameLocalizations.of(context).manual),
                  ),
                  PopupMenuItem(
                    onTap: () => _over(
                      openSettings(context, widget.store.settings, _sounds),
                    ),
                    child: Text(FrameLocalizations.of(context).settings),
                  ),
                ],
              ),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                _Overview(
                  view: view,
                  players: _session.players,
                  goal: _goal,
                  rounds: _mission?.limit,
                ),
                if (online != null)
                  OnlineBar(
                    session: online,
                    onTap: () => _showSheet(PlayersSheet(session: online)),
                  ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final wide =
                          constraints.maxWidth > 700 &&
                          constraints.maxWidth > constraints.maxHeight;
                      final hint = switch (_training) {
                        final training? => _hint(l, training, above: !wide),
                        null => null,
                      };
                      final side = Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: SingleChildScrollView(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [if (wide) ?hint, panel],
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            end,
                          ],
                        ),
                      );
                      // The same size at all times, so that no star moves
                      // away under the finger.
                      return wide
                          ? Row(
                              children: [
                                Expanded(child: map),
                                SizedBox(width: 340, child: side),
                              ],
                            )
                          : Column(
                              children: [
                                ?hint,
                                Expanded(child: map),
                                SizedBox(
                                  height: (constraints.maxHeight * 0.42).clamp(
                                    180,
                                    300,
                                  ),
                                  child: side,
                                ),
                              ],
                            );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Hides everything while the device is passed on.
class _Handover extends StatelessWidget {
  const _Handover({required this.session, required this.onReady});

  final GameSession session;
  final VoidCallback onReady;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final player = session.view.player;
    return Scaffold(
      appBar: AppBar(title: Text(l.roundN(session.view.round))),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.person, size: 64, color: markOf(context, player)),
                const SizedBox(height: 16),
                Text(
                  l.turnOf(l.player(player, session.players)),
                  style: text.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(l.passOn, textAlign: TextAlign.center),
                const SizedBox(height: 24),
                FilledButton(
                  autofocus: true,
                  onPressed: onReady,
                  child: Text(l.continueTurn),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The own size in one line.
class _Overview extends StatelessWidget {
  const _Overview({
    required this.view,
    required this.players,
    this.goal,
    this.rounds,
  });

  final PlayerView view;
  final Players players;

  /// Of an exercise or a mission.
  final Goal? goal;

  /// How many there are, if there is a hurry.
  final int? rounds;

  String _nameOf(int star) => view.stars[star]?.name ?? '?';

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final share = view.ownRate * 100 ~/ view.totalRate;
    final needed = view.config.victory.sharePercent;
    final last = switch (goal) {
      Hold(:final rounds) => rounds,
      _ => rounds,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Wrap(
        spacing: 16,
        children: [
          Text('${l.stars}: ${view.ownStars.length}'),
          Text('${l.ships}: ${view.ownShips}'),
          Text('${l.production}: ${view.ownRate}'),
          switch (goal) {
            null => Text(
              needed == null
                  ? l.shareOfMap(share)
                  : l.shareOfGoal(share, needed),
            ),
            ReachRate(:final rate) => Text(l.goalRate(view.ownRate, rate)),
            TakeStars(:final stars) when !stars.every(view.stars.containsKey) =>
              Text(l.goalHidden),
            TakeStars(:final stars) => Text(
              l.goalStars(
                stars.where((s) => view.stars[s]?.owner == view.player).length,
                stars.length,
              ),
            ),
            Defeat() => Text(l.goalDefeat),
            TakeTogether() => Text(l.goalTogether),
            Hold(:final stars) => Text(
              l.goalHold(l.namesOf([for (final s in stars) _nameOf(s)])),
            ),
            final Free goal => Text(l.goalFree(goal.left(view).length)),
            Topple(:final player) => Text(
              l.goalTopple(l.player(player, players)),
            ),
            _ => const SizedBox(),
          },
          if (last != null && view.round <= last)
            Text(l.roundsLeft(last - view.round + 1)),
          if (view.ownStars.any((s) => s.unrest > 0))
            Text(
              l.unrestSomewhere,
              style: TextStyle(color: warningOf(context)),
            ),
        ],
      ),
    );
  }
}
