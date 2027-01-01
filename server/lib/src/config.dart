import 'package:turn_frame_server/turn_frame_server.dart';

import 'legal.dart';

/// Settings from the environment, so they fit into any container setup.
class ServerConfig {
  const ServerConfig({
    this.port = 8080,
    this.database = 'wrs.db',
    this.web,
    this.password = '',
    this.maxGames = 200,
    this.behindProxy = false,
    this.certificate,
    this.key,
    this.operator,
    this.localPush = false,
    this.graceAfterStart = const Duration(hours: 1),
  });

  /// Throws a [FormatException] for values that make no sense.
  factory ServerConfig.fromEnvironment(Map<String, String> values) {
    final env = Environment('WRS_', values)
      ..belongTogether('TLS_CERT', 'TLS_KEY');
    final operator = [
      for (final line in (env.text('OPERATOR') ?? '').split(';'))
        if (line.trim().isNotEmpty) line.trim(),
    ];
    final email = env.text('EMAIL');
    if (operator.isEmpty != (email == null)) {
      throw const FormatException('WRS_OPERATOR and WRS_EMAIL belong together');
    }
    final logDays = env.number('LOG_DAYS', 0);
    return ServerConfig(
      operator: email == null
          ? null
          : Operator(operator, email, logDays: logDays == 0 ? null : logDays),
      port: env.number('PORT', 8080),
      database: '${env.text('DATA') ?? '.'}/wrs.db',
      web: env.text('WEB'),
      password: env.text('PASSWORD') ?? '',
      maxGames: env.number('MAX_GAMES', 200),
      behindProxy: env.flag('BEHIND_PROXY'),
      localPush: env.flag('LOCAL_PUSH'),
      certificate: env.text('TLS_CERT'),
      key: env.text('TLS_KEY'),
    );
  }

  final int port;

  /// File name, or `:memory:` for tests.
  final String database;

  /// Folder with the web app, if it is to be delivered as well.
  final String? web;

  /// Needed to create games. Empty if everyone may.
  final String password;

  /// Waiting and running games together.
  final int maxGames;

  /// Whether to believe the client address a proxy reports. Without a proxy
  /// anybody could make one up.
  final bool behindProxy;

  /// Whether players may be woken through a service in the own network, also
  /// unencrypted.
  final bool localPush;
  final String? certificate;
  final String? key;

  /// Shown in the legal notice and privacy policy; without it there are none.
  final Operator? operator;

  /// Nobody misses a round because the server was down: this much time is left
  /// at least, unless the limit of the game is shorter.
  final Duration graceAfterStart;
}
