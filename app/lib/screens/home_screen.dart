import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:turn_frame_app/turn_frame_app.dart' hide OnlineGames;

import '../l10n/app_localizations.dart';
import '../online/online_games.dart';
import '../online/online_store.dart';
import '../session/backup.dart';
import '../session/career.dart';
import '../session/game_session.dart';
import '../session/save_store.dart';
import '../session/training.dart';
import '../settings.dart';
import '../texts.dart';
import 'campaign_screen.dart';
import 'game_screen.dart';
import 'manual_screen.dart';
import 'new_game_screen.dart';
import 'scenery.dart';
import 'training_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.store, required this.online});

  final SaveStore store;
  final OnlineStore online;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<SaveInfo>? _games;
  Map<Medal, int> _medals = const {};
  Set<Exercise> _exercises = const {};
  List<Outcome> _outcomes = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final games = [
      for (final g in await widget.store.list())
        if (!g.isExercise) g,
    ];
    final medals = await widget.store.career.medals();
    final exercises = await widget.store.career.exercises();
    final outcomes = await widget.store.career.outcomes();
    if (!mounted) return;
    setState(() {
      _games = games;
      _medals = medals;
      _exercises = exercises;
      _outcomes = outcomes;
    });
  }

  /// Goes on as long as the player wants the same once more.
  Future<void> _play(LocalSession first) async {
    LocalSession? session = first;
    while (session != null && mounted) {
      final now = session;
      session = await Navigator.push(
        context,
        MaterialPageRoute<LocalSession>(
          builder: (_) => GameScreen(session: now, store: widget.store),
        ),
      );
    }
    await _refresh();
  }

  Future<void> _readManual() =>
      ManualScreen.open(context, music: widget.store.sounds.music);

  Future<void> _new() async {
    final session = await Navigator.push(
      context,
      MaterialPageRoute<LocalSession>(
        builder: (_) => NewGameScreen(store: widget.store),
      ),
    );
    if (session != null && mounted) await _play(session);
  }

  Future<void> _open(String id) async {
    final session = await widget.store.load(id);
    if (!mounted) return;
    if (session != null) return _play(session);
    showMessage(context, AppLocalizations.of(context).loadFailed);
  }

  Future<void> _train() => _show(TrainingScreen(store: widget.store));

  Future<void> _campaign() => _show(CampaignScreen(store: widget.store));

  Future<void> _show(Widget page) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => page),
    );
    await _refresh();
  }

  Future<void> _career({bool showNumbers = false}) {
    final l = AppLocalizations.of(context);
    return Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => CareerPage(
          awards: l.awardGroups(_medals),
          numbers: l.careerNumbers(FrameLocalizations.of(context), _outcomes),
          note: l.awardsNote,
          showNumbers: showNumbers,
        ),
      ),
    );
  }

  Future<void> _delete(String id) async {
    await widget.store.delete(id);
    await _refresh();
  }

  Future<void> _backUp() async {
    final isSecret = (await widget.online.tickets()).isNotEmpty;
    if (!mounted) return;
    await backupOf(widget.online).save(context, isSecret: isSecret);
  }

  Future<void> _restore() async {
    await backupOf(widget.online).restore(context);
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context), f = FrameLocalizations.of(context);
    final last = _games?.where((g) => !g.isOver).firstOrNull;
    final isNew = (_games?.isEmpty ?? false) && _exercises.isEmpty;
    final awards = l.awardGroups(_medals);
    return StartPage(
      banner: GameBanner(
        leading: ManualButton(color: Colors.white, onPressed: _readManual),
        action: SoundButton(
          widget.store.settings,
          Toggles.sound,
          music: Toggles.music,
          color: Colors.white,
        ),
      ),
      play: OnlineGames(
        store: widget.online,
        onReturn: _refresh,
        menu: [
          PlayButtons(onNew: _new, last: last == null ? null : _saved(l, last)),
          const SizedBox(height: 12),
          MenuButton(
            icon: Icons.school_outlined,
            label: l.training,
            invitation: isNew ? l.trainingNew : null,
            onPressed: _train,
          ),
          const SizedBox(height: 12),
          MenuButton(
            icon: Icons.auto_stories_outlined,
            label: l.campaign,
            onPressed: _campaign,
          ),
          const SizedBox(height: 12),
        ],
      ),
      awards: AwardStrip(awards, onTap: _career),
      saved: SavedGames([
        for (final g in _games ?? const <SaveInfo>[]) _saved(l, g),
      ]),
      links: PageLinks([
        (Icons.menu_book, f.manual, _readManual),
        (Icons.bar_chart, f.career, () => _career(showNumbers: true)),
        (
          Icons.settings,
          f.settings,
          () =>
              openSettings(context, widget.store.settings, widget.store.sounds),
        ),
        (Icons.save_alt, f.backUp, _backUp),
        (Icons.settings_backup_restore, f.restore, _restore),
        (
          Icons.policy_outlined,
          f.legal,
          () => LegalScreen.open(context, widget.online.usualServer),
        ),
      ]),
    );
  }

  SavedGame _saved(AppLocalizations l, SaveInfo game) => SavedGame(
    title: switch (game.seats) {
      final seats? => [
        for (var p = 0; p < seats.length; p++)
          l.playerName(
            p,
            Players(seats.indexOf(Seat.human), seats, names: game.names),
          ),
      ].join(', '),
      null => l.playersN(game.players),
    },
    details: [
      if (game.rules case final rules?) l.rulesName(rules),
      l.size(game.size),
    ],
    progress: l.roundN(game.round),
    isOver: game.isOver,
    savedAt: game.savedAt,
    onOpen: () => _open(game.id),
    onDelete: () => _delete(game.id),
  );
}
