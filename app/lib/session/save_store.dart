import 'dart:convert';

import 'package:turn_frame_app/turn_frame_app.dart';
import 'package:wrs_core/wrs_core.dart';

import '../settings.dart';
import '../sound/sounds.dart';
import 'career.dart';
import 'game_session.dart';

/// What the list of saved games shows.
class SaveInfo {
  const SaveInfo({
    required this.id,
    required this.round,
    required this.players,
    required this.size,
    required this.savedAt,
    required this.isOver,
    this.isExercise = false,
    this.seats,
    this.names,
    this.rules,
  });

  SaveInfo.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      round = j['round'] as int,
      players = j['players'] as int,
      size = GalaxySize.values.byName(j['size'] as String),
      savedAt = DateTime.fromMillisecondsSinceEpoch(j['savedAt'] as int),
      isOver = j['over'] as bool,
      isExercise = j['exercise'] as bool? ?? false,
      seats = switch (j['seats']) {
        final List<dynamic> names => [
          for (final n in names) Seat.values.asNameMap()[n] ?? Seat.balanced,
        ],
        _ => null,
      },
      names = (j['names'] as List?)?.cast<String>(),
      rules = RuleSet.values.asNameMap()[j['rules']];

  final String id;
  final int round, players;
  final GalaxySize size;
  final DateTime savedAt;
  final bool isOver;

  /// Kept with the exercises or missions and not in the list of games.
  final bool isExercise;

  /// Missing until an old game is saved again.
  final List<Seat>? seats;
  final List<String>? names;
  final RuleSet? rules;

  Map<String, dynamic> toJson() => {
    'id': id,
    'round': round,
    'players': players,
    'size': size.name,
    'savedAt': savedAt.millisecondsSinceEpoch,
    'over': isOver,
    if (isExercise) 'exercise': true,
    if (seats case final seats?) 'seats': [for (final s in seats) s.name],
    'names': ?names,
    'rules': ?rules?.name,
  };
}

class SaveStore {
  SaveStore(this.storage);

  final TextStorage storage;

  // Saves run one after another, so an older one never replaces a newer one.
  Future<void> _last = Future.value();

  late final settings = Settings(
    storage,
    Toggles.all,
    levels: Levels.all,
    choices: const [appLook],
  );
  late final sounds = GameSounds(settings);
  late final career = Career(storage);

  /// What was chosen for the last new game, in the form called [form]. Null if
  /// there is nothing that [read] understands.
  Future<T?> lastSetup<T>(
    String form,
    T Function(Map<String, dynamic> json) read,
  ) async {
    try {
      final text = await storage.read('setting.setup.$form');
      return text == null
          ? null
          : read(jsonDecode(text) as Map<String, dynamic>);
    } on Object {
      // Perhaps from a version with other settings.
      return null;
    }
  }

  Future<void> setLastSetup(String form, Map<String, dynamic> json) async {
    try {
      await storage.write('setting.setup.$form', jsonEncode(json));
    } on Object {
      // Then it is only forgotten.
    }
  }

  /// Newest first. Unreadable entries are left out.
  Future<List<SaveInfo>> list() async {
    await _last;
    final infos = <SaveInfo>[];
    for (final key in await storage.keys()) {
      if (!key.startsWith('info.')) continue;
      try {
        infos.add(
          SaveInfo.fromJson(
            jsonDecode((await storage.read(key))!) as Map<String, dynamic>,
          ),
        );
      } on Object {
        continue;
      }
    }
    return infos..sort((a, b) => b.savedAt.compareTo(a.savedAt));
  }

  /// Null if the game is missing, damaged or from another version.
  Future<LocalSession?> load(String id) async {
    try {
      final text = await storage.read('game.$id');
      return text == null
          ? null
          : LocalSession.fromJson(jsonDecode(text) as Map<String, dynamic>);
    } on Object {
      return null;
    }
  }

  Future<void> save(LocalSession session) {
    final view = session.view;
    final game = jsonEncode(session.toJson());
    final info = SaveInfo(
      id: session.id,
      round: view.round,
      players: view.config.players,
      size: view.config.size,
      savedAt: DateTime.now(),
      isOver: session.isOver,
      isExercise: session.goal != null,
      seats: session.seats,
      names: session.names,
      rules: view.config.rules,
    );
    final done = _last.then((_) async {
      await storage.write('game.${info.id}', game);
      await storage.write('info.${info.id}', jsonEncode(info.toJson()));
    });
    _last = done.catchError((_) {});
    return done;
  }

  Future<void> delete(String id) async {
    await _last;
    await storage.remove('info.$id');
    await storage.remove('game.$id');
  }

  /// All readable games.
  BackupPart get backupPart => BackupPart(
    'games',
    export: () async => [
      for (final info in await list())
        if (await storage.read('game.${info.id}') case final game?)
          {'info': info.toJson(), 'game': jsonDecode(game)},
    ],
    import: (data) => _import(objectsIn(data)),
  );

  /// Takes over games unless the state here is newer. Returns how many.
  /// Unreadable ones are left out.
  Future<int> _import(List<Map<String, dynamic>> games) async {
    final known = {for (final i in await list()) i.id: i.savedAt};
    var count = 0;
    for (final g in games) {
      final SaveInfo info;
      final LocalSession session;
      try {
        info = SaveInfo.fromJson(g['info'] as Map<String, dynamic>);
        session = LocalSession.fromJson(g['game'] as Map<String, dynamic>);
      } on Object {
        continue;
      }
      if (session.id != info.id) continue;
      if (known[info.id] case final here? when !info.savedAt.isAfter(here)) {
        continue;
      }
      await storage.write('game.${info.id}', jsonEncode(session.toJson()));
      await storage.write('info.${info.id}', jsonEncode(info.toJson()));
      count++;
    }
    return count;
  }
}
