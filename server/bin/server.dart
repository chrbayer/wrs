import 'dart:io';

import 'package:turn_frame_server/turn_frame_server.dart';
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
    final secure = config.certificate != null;
    exit(await isHealthy(config.port, secure: secure) ? 0 : 1);
  }
  final server = await WrsServer.start(config);
  print(
    'Listening on port ${server.port}'
    '${config.certificate == null ? '' : ' with TLS'}, '
    'games are in ${config.database}, '
    '${config.password.isEmpty ? 'everyone may create games' : 'creating games takes a password'}',
  );
  await untilStopped();
  await server.stop();
  exit(0);
}
