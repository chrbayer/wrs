import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:wrs_core/wrs_core.dart';

import 'advisor.dart';
import 'game_session.dart';

/// Where texts are kept between two starts of the app.
abstract class TextStorage {
  Future<Set<String>> keys();
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> remove(String key);
}

class PreferencesStorage implements TextStorage {
  final _prefs = SharedPreferencesAsync();

  @override
  Future<Set<String>> keys() => _prefs.getKeys();
  @override
  Future<String?> read(String key) => _prefs.getString(key);
  @override
  Future<void> write(String key, String value) => _prefs.setString(key, value);
  @override
  Future<void> remove(String key) => _prefs.remove(key);
}

/// What the list of saved games shows.
class SaveInfo {
  const SaveInfo({
    required this.id,
    required this.round,
    required this.players,
    required this.size,
    required this.savedAt,
    required this.isOver,
  });

  SaveInfo.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      round = j['round'] as int,
      players = j['players'] as int,
      size = GalaxySize.values.byName(j['size'] as String),
      savedAt = DateTime.fromMillisecondsSinceEpoch(j['savedAt'] as int),
      isOver = j['over'] as bool;

  final String id;
  final int round, players;
  final GalaxySize size;
  final DateTime savedAt;
  final bool isOver;

  Map<String, dynamic> toJson() => {
    'id': id,
    'round': round,
    'players': players,
    'size': size.name,
    'savedAt': savedAt.millisecondsSinceEpoch,
    'over': isOver,
  };
}

class SaveStore {
  SaveStore(this.storage);

  final TextStorage storage;

  // Saves run one after another, so an older one never replaces a newer one.
  Future<void> _last = Future.value();

  static const _overview = 'setting.overview';

  /// Whether the player wants the small map in the corner.
  Future<bool> showsOverview() async {
    try {
      return await storage.read(_overview) != 'off';
    } on Object {
      return true;
    }
  }

  Future<void> setShowsOverview({required bool on}) async {
    try {
      await storage.write(_overview, on ? 'on' : 'off');
    } on Object {
      // Then it is only forgotten.
    }
  }

  static const _model = 'setting.model';

  Future<ModelServer> modelServer() async {
    try {
      if (jsonDecode(await storage.read(_model) ?? '') case [
        final String address,
        final String model,
      ]) {
        return ModelServer(address, model);
      }
    } on Object {
      // Then as if it had never been set.
    }
    return ModelServer.standard;
  }

  Future<void> setModelServer(ModelServer server) async {
    try {
      await storage.write(_model, jsonEncode([server.address, server.model]));
    } on Object {
      // Then it is only forgotten.
    }
  }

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
}
