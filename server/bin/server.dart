import 'dart:async';
import 'dart:io';

import 'package:wrs_server/wrs_server.dart';

Future<void> main(List<String> arguments) async {
  final ServerConfig config;
  try {
    config = ServerConfig.fromEnvironment(Platform.environment);
  } on FormatException catch (e) {
    stderr.writeln(e.message);
    exit(64);
  }
  if (arguments.contains('--health')) {
    exit(await _isHealthy(config) ? 0 : 1);
  }
  final server = await WrsServer.start(config);
  print(
    'Listening on port ${server.port}'
    '${config.certificate == null ? '' : ' with TLS'}, '
    'games are in ${config.database}, '
    '${config.password.isEmpty ? 'everyone may create games' : 'creating games takes a password'}',
  );
  final stop = Completer<void>();
  for (final signal in [ProcessSignal.sigterm, ProcessSignal.sigint]) {
    signal.watch().listen((_) {
      if (!stop.isCompleted) stop.complete();
    });
  }
  await stop.future;
  await server.stop();
  exit(0);
}

/// For the health check of the container, which has no other tools.
Future<bool> _isHealthy(ServerConfig config) async {
  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 3)
    // The certificate is made out to the public name, not to this address.
    ..badCertificateCallback = (_, _, _) => true;
  try {
    final scheme = config.certificate == null ? 'http' : 'https';
    final request = await client.getUrl(
      Uri.parse('$scheme://127.0.0.1:${config.port}/api/health'),
    );
    final response = await request.close();
    return response.statusCode == HttpStatus.ok;
  } on Object {
    return false;
  }
}
