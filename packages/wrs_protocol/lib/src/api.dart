import 'package:turn_frame/client.dart';

import 'messages.dart';

extension RefusalReason on ServerException {
  ServerError get error => errorByName(reason);
}

/// Requests outside of a running game.
class ServerApi extends FrameApi {
  ServerApi(super.server, {super.client}) : super(version: protocolVersion);

  /// Returns the ticket of the creator.
  Future<String> create(GameRequest request) =>
      takeSeat('create', request.toJson());

  /// Waiting games that anybody may join, the newest first.
  Future<List<OpenGame>> openGames() async => [
    for (final game in (await post('open', {}))['games'] as List)
      OpenGame.fromJson(game as Map<String, dynamic>),
  ];

  /// Null for tickets the server does not know (any more).
  Future<List<GameInfo?>> status(List<String> tickets) async => [
    for (final info
        in (await post('status', {'tickets': tickets}))['games'] as List)
      info == null ? null : GameInfo.fromJson(info as Map<String, dynamic>),
  ];
}
