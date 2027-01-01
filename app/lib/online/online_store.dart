import 'package:turn_frame_app/turn_frame_app.dart';
import 'package:wrs_protocol/client.dart';

import '../session/save_store.dart';

/// How servers are reached. Tests replace these.
ServerApi Function(Uri server) openApi = ServerApi.new;
GameConnection Function(Uri server, String ticket) openConnection =
    GameConnection.new;

/// Keeps the tickets of this device and what was last typed into the forms.
class OnlineStore extends TicketStore {
  OnlineStore(this.saves, {super.alerts})
    // The web version belongs to the server it comes from.
    : super(saves.storage, usualServer: webServer ?? publicServer);

  /// Of the links that open a game in the app.
  static const scheme = 'weltraumschlacht';

  /// For the settings of the map.
  final SaveStore saves;

  /// Open to everyone. Any other server can be chosen in the app.
  static final publicServer = Uri.parse('https://wrs.criby.de/');
}
