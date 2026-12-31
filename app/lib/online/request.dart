import 'package:wrs_protocol/client.dart';
import 'package:flutter/widgets.dart';

import '../l10n/app_localizations.dart';
import '../screens/dialogs.dart';
import '../texts.dart';
import 'online_store.dart';

/// Runs a request and shows why it failed. Returns null in that case.
Future<T?> request<T>(
  BuildContext context,
  Uri server,
  Future<T> Function(ServerApi api) action, {
  void Function(ServerError error)? onRefused,
}) async {
  final l = AppLocalizations.of(context);
  final api = openApi(server);
  try {
    return await action(api);
  } on ServerException catch (e) {
    onRefused?.call(e.error);
    if (context.mounted) showMessage(context, l.serverError(e.error));
  } on Unreachable {
    if (context.mounted) showMessage(context, l.unreachable);
  } finally {
    api.close();
  }
  return null;
}
