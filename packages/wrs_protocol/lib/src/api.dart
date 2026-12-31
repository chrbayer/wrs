import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import 'legal.dart';
import 'messages.dart';

/// The server refused a request.
class ServerException implements Exception {
  const ServerException(this.error);
  final ServerError error;
  @override
  String toString() => 'ServerException: ${error.name}';
}

/// The server cannot be reached, or something else answers at its address.
class Unreachable implements Exception {
  const Unreachable();
}

/// Requests outside of a running game.
class ServerApi {
  ServerApi(this.server, {http.Client? client})
    : _client = client ?? http.Client();

  /// Ends in a slash, see `serverAddress`.
  final Uri server;
  final http.Client _client;

  static const _timeout = Duration(seconds: 20);

  /// Whether creating a game takes a password.
  Future<bool> needsPassword() async =>
      (await _post('info', {}))['password'] as bool;

  /// Who runs the server and what it does with data, in [language] if it
  /// can. Empty if the server does not say.
  Future<List<LegalPage>> legal(String language) async => [
    for (final page
        in (await _post('legal', {'language': language}))['pages'] as List)
      LegalPage.fromJson(page as Map<String, dynamic>),
  ];

  /// Returns the ticket of the creator.
  Future<String> create(GameRequest request) =>
      _takeSeat('create', request.toJson());

  /// Returns the ticket of the new player.
  Future<String> join(String code, String name) =>
      _takeSeat('join', {'code': code, 'name': name});

  /// Waiting games that anybody may join, the newest first.
  Future<List<OpenGame>> openGames() async => [
    for (final game in (await _post('open', {}))['games'] as List)
      OpenGame.fromJson(game as Map<String, dynamic>),
  ];

  /// Joins one of the [openGames]. Returns the ticket of the new player.
  Future<String> joinOpen(String id, String name) =>
      _takeSeat('joinOpen', {'id': id, 'name': name});

  /// How long to wait before asking for a seat again.
  static const _pause = Duration(seconds: 2);

  /// The ticket is made up here, so the same request can be sent again if the
  /// answer got lost, for example because the server was just restarted.
  /// Otherwise a seat would be taken by somebody who does not know of it.
  Future<String> _takeSeat(String action, Map<String, dynamic> body) async {
    final random = Random.secure();
    final ticket = base64Url.encode([
      for (var i = 0; i < 24; i++) random.nextInt(256),
    ]);
    for (var attempt = 1; ; attempt++) {
      try {
        final answer = await _post(action, {...body, 'ticket': ticket});
        return answer['ticket'] as String;
      } on Unreachable {
        if (attempt == 3) rethrow;
        await Future<void>.delayed(_pause);
      }
    }
  }

  /// Null for tickets the server does not know (any more).
  Future<List<GameInfo?>> status(List<String> tickets) async => [
    for (final info
        in (await _post('status', {'tickets': tickets}))['games'] as List)
      info == null ? null : GameInfo.fromJson(info as Map<String, dynamic>),
  ];

  /// Computers take the open seats.
  Future<void> start(String ticket) => _post('start', {'ticket': ticket});

  /// Leaves a game that has not started. Its creator ends it for all.
  Future<void> leave(String ticket) => _post('leave', {'ticket': ticket});

  /// Invalidates the ticket of [seat] and returns a new one.
  Future<String> replaceTicket(String ticket, int seat) async =>
      (await _post('replace', {'ticket': ticket, 'seat': seat}))['ticket']
          as String;

  void close() => _client.close();

  Future<Map<String, dynamic>> _post(
    String action,
    Map<String, dynamic> body,
  ) async {
    final Object? answer;
    try {
      final response = await _client
          .post(
            server.resolve('api/$action'),
            headers: {'content-type': 'application/json'},
            body: jsonEncode({...body, 'version': protocolVersion}),
          )
          .timeout(_timeout);
      answer = jsonDecode(utf8.decode(response.bodyBytes));
    } on Object {
      throw const Unreachable();
    }
    if (answer is! Map<String, dynamic>) throw const Unreachable();
    if (answer['error'] case final error?) {
      throw ServerException(errorByName(error));
    }
    return answer;
  }
}
