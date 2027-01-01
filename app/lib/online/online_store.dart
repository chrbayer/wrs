import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:wrs_protocol/client.dart';

import '../session/save_store.dart';

/// How servers are reached. Tests replace these.
ServerApi Function(Uri server) openApi = ServerApi.new;
GameConnection Function(Uri server, String ticket) openConnection =
    GameConnection.new;

/// Address the web app was loaded from; its server is most likely meant.
Uri? get webServer =>
    kIsWeb ? serverAddress(Uri.base.removeFragment().toString()) : null;

/// A seat in an online game. Whoever has the ticket has the seat.
class OnlineTicket {
  const OnlineTicket(this.server, this.ticket, {this.names = const []});

  OnlineTicket.fromJson(Map<String, dynamic> j)
    : server = Uri.parse(j['server'] as String),
      ticket = j['ticket'] as String,
      names = (j['names'] as List).cast<String>();

  final Uri server;
  final String ticket;

  /// Of the humans as last seen, for when the server cannot be reached.
  final List<String> names;

  Map<String, dynamic> toJson() => {
    'server': '$server',
    'ticket': ticket,
    'names': names,
  };
}

/// Keeps the tickets of this device and what was last typed into the forms.
class OnlineStore extends ChangeNotifier {
  OnlineStore(this.saves);

  /// For the settings of the map.
  final SaveStore saves;

  /// Suggested to those who have never chosen one.
  static final publicServer = Uri.parse('https://wrs.criby.de/');

  /// In the browser, the server the app comes from.
  static Uri get usualServer => webServer ?? publicServer;

  static const _key = 'online.tickets';
  static const _server = 'online.server', _name = 'online.name';

  TextStorage get _storage => saves.storage;
  Future<void> _last = Future.value();

  Future<List<OnlineTicket>> tickets() async {
    try {
      final text = await _storage.read(_key);
      if (text == null) return [];
      return [
        for (final t in jsonDecode(text) as List)
          OnlineTicket.fromJson(t as Map<String, dynamic>),
      ];
    } on Object {
      return [];
    }
  }

  /// Newest first. Replaces an entry with the same ticket.
  Future<void> add(OnlineTicket ticket) => _change(
    (list) => [ticket, ...list.where((t) => t.ticket != ticket.ticket)],
  );

  Future<void> remove(String ticket) =>
      _change((list) => [...list.where((t) => t.ticket != ticket)]);

  /// Remembers the names without changing the order.
  Future<void> rename(String ticket, List<String> names) => _change(
    (list) => [
      for (final t in list)
        t.ticket == ticket ? OnlineTicket(t.server, ticket, names: names) : t,
    ],
  );

  // One change after another, so none gets lost.
  Future<void> _change(List<OnlineTicket> Function(List<OnlineTicket>) change) {
    final done = _last.then((_) async {
      final list = change(await tickets());
      await _storage.write(
        _key,
        jsonEncode([for (final t in list) t.toJson()]),
      );
      notifyListeners();
    });
    _last = done.catchError((_) {});
    return done;
  }

  /// The web version belongs to the server it comes from.
  Future<String> lastServer() async => await _read(_server) ?? '$usualServer';
  Future<String> lastName() async => await _read(_name) ?? '';

  Future<String?> _read(String key) async {
    try {
      return await _storage.read(key);
    } on Object {
      return null;
    }
  }

  Future<void> remember(Uri server, String name) async {
    try {
      await _storage.write(_server, '$server');
      await _storage.write(_name, name);
    } on Object {
      // Then it is only forgotten.
    }
  }
}
