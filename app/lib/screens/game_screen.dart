import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wrs_core/wrs_core.dart';

import '../l10n/app_localizations.dart';
import '../map/camera.dart';
import '../map/map_view.dart';
import '../session/advisor.dart';
import '../session/game_session.dart';
import '../session/save_store.dart';
import '../texts.dart';
import '../theme.dart';
import 'manual_screen.dart';
import 'pact_sheet.dart';
import 'report_sheet.dart';
import 'star_panel.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.session, required this.store});

  final LocalSession session;
  final SaveStore store;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  final _camera = MapCamera();
  int? _selected, _target;

  /// Once is enough.
  bool _toldFailure = false;

  /// What the player used last; the hints depend on it.
  bool _mouse = switch (defaultTargetPlatform) {
    TargetPlatform.android ||
    TargetPlatform.iOS ||
    TargetPlatform.fuchsia => false,
    _ => true,
  };

  LocalSession get _session => widget.session;

  @override
  void initState() {
    super.initState();
    _camera.frame(_session.view.stars.values);
    _session.addListener(_changed);
    unawaited(_save());
    unawaited(_loadOverview());
    if (_session.seats.contains(Seat.model)) unawaited(_findAdvisor());
  }

  @override
  void dispose() {
    _session
      ..removeListener(_changed)
      ..dispose();
    _camera.dispose();
    super.dispose();
  }

  void _changed() {
    setState(() {});
    unawaited(_save());
  }

  Future<void> _save() async {
    try {
      await widget.store.save(_session);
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
            !_session.isOver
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

  Future<void> _findAdvisor() async {
    final server = await widget.store.modelServer();
    if (mounted) _session.useAdvisor(advisorFor(server));
  }

  Future<void> _loadOverview() async {
    final on = await widget.store.showsOverview();
    if (mounted && on != _camera.overview) _camera.overview = on;
  }

  void _toggleOverview() {
    _camera.overview = !_camera.overview;
    unawaited(widget.store.setShowsOverview(on: _camera.overview));
  }

  void _select(int? star) => setState(() {
    _selected = star;
    _target = null;
  });

  Future<void> _endRound() async {
    if (_session.isOver || _session.isBusy) return;
    _target = null;
    await _session.endRound();
    if (!mounted) return;
    if (_session.modelFailed && !_toldFailure) {
      _toldFailure = true;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).modelFailed)),
      );
    }
    if (_session.waits) {
      _select(null);
      return;
    }
    // The star may be lost.
    if (!_session.view.stars.containsKey(_selected)) _select(null);
    if (_session.isOver) {
      await _showEnd();
    } else if (_session.report.isNotEmpty) {
      await _showReport();
    }
  }

  /// The next player has taken the device.
  Future<void> _takeOver() async {
    _session.takeOver();
    _camera.frame(_session.view.stars.values);
    if (_session.report.isNotEmpty) await _showReport();
  }

  Future<void> _showReport() async {
    final star = await showModalBottomSheet<int>(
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
      ),
    );
    if (star == null || !mounted) return;
    final place = _session.view.stars[star];
    if (place == null) return;
    _select(star);
    _camera.show(place.x, place.y);
  }

  Future<void> _showPacts() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    constraints: BoxConstraints(
      maxWidth: 640,
      maxHeight: MediaQuery.sizeOf(context).height * 0.8,
    ),
    builder: (_) => PactSheet(session: _session),
  );

  Future<void> _showEnd() async {
    final l = AppLocalizations.of(context);
    final view = _session.view;
    final players = _session.players;
    final won = view.winner == view.player && players.isMe(view.player);
    // With several humans it is nobody's defeat alone.
    final shared = !players.isMe(view.player);
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: Icon(won ? Icons.emoji_events : Icons.flag, size: 40),
        title: Text(
          won
              ? l.victory
              : shared
              ? l.gameOver
              : l.defeat,
        ),
        content: Text(
          won
              ? l.youWon(view.round)
              : view.winner == null
              ? l.lostIn(view.round)
              : l.wonBy(l.player(view.winner, players), view.round),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.viewMap),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.backToMenu),
          ),
        ],
      ),
    );
    if ((leave ?? false) && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    if (_session.waits) {
      return _Handover(session: _session, onReady: _takeOver);
    }
    final view = _session.view;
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
            child: Text(l.backToMenu),
          )
        : FilledButton.icon(
            onPressed: _session.isBusy ? null : _endRound,
            icon: _session.isBusy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.skip_next),
            label: Text(_session.isBusy ? l.modelThinks : l.endRound),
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
                  CheckedPopupMenuItem(
                    checked: _camera.overview,
                    onTap: _toggleOverview,
                    child: Text(l.overview),
                  ),
                  PopupMenuItem(
                    onTap: () => ManualScreen.open(context),
                    child: Text(l.manual),
                  ),
                ],
              ),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                _Overview(view: view),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final wide =
                          constraints.maxWidth > 700 &&
                          constraints.maxWidth > constraints.maxHeight;
                      final side = Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: SingleChildScrollView(child: panel),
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
                Icon(Icons.person, size: 64, color: colorOf(player)),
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
  const _Overview({required this.view});

  final PlayerView view;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final share = view.ownRate * 100 ~/ view.totalRate;
    final goal = view.config.victory.sharePercent;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Wrap(
        spacing: 16,
        children: [
          Text('${l.stars}: ${view.ownStars.length}'),
          Text('${l.ships}: ${view.ownShips}'),
          Text('${l.production}: ${view.ownRate}'),
          Text(goal == null ? l.shareOfMap(share) : l.shareOfGoal(share, goal)),
          if (view.ownStars.any((s) => s.unrest > 0))
            Text(l.unrestSomewhere, style: const TextStyle(color: warning)),
        ],
      ),
    );
  }
}
