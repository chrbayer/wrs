import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:wrs_ai/wrs_ai.dart';

/// Where the language model of the player runs.
class ModelServer {
  const ModelServer(this.address, [this.model = '']);

  static const standard = ModelServer('http://localhost:8001');

  final String address;

  /// Only needed by servers with more than one.
  final String model;

  Uri uri(String path) {
    var text = address.trim();
    if (!text.contains('://')) text = 'http://$text';
    while (text.endsWith('/')) {
      text = text.substring(0, text.length - 1);
    }
    return Uri.parse('$text$path');
  }
}

/// Somebody who answers the questions of an [AdvisedTurn].
abstract class Advisor {
  Future<String> ask(AdvisedTurn turn);
  void close();
}

/// Replaced in tests.
@visibleForTesting
Advisor Function(ModelServer server) makeAdvisor = HttpAdvisor.new;

Advisor advisorFor(ModelServer server) => makeAdvisor(server);

class HttpAdvisor implements Advisor {
  HttpAdvisor(this.server) : _client = http.Client();

  final ModelServer server;
  final http.Client _client;

  @override
  Future<String> ask(AdvisedTurn turn) async {
    final response = await _client.post(
      server.uri('/v1/chat/completions'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(turn.request(model: server.model)),
    );
    if (response.statusCode != 200) {
      throw http.ClientException('Status ${response.statusCode}');
    }
    return AdvisedTurn.answerIn(utf8.decode(response.bodyBytes));
  }

  /// Whether a language model answers there.
  static Future<bool> check(ModelServer server) async {
    try {
      final response = await http
          .get(server.uri('/v1/models'))
          .timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } on Object {
      return false;
    }
  }

  @override
  void close() => _client.close();
}
