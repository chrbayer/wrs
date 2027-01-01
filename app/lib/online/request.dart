import 'package:flutter/widgets.dart';
import 'package:turn_frame_app/turn_frame_app.dart' as frame;
import 'package:wrs_protocol/client.dart';

/// Runs a request and shows why it failed. Returns null in that case.
Future<T?> request<T>(
  BuildContext context,
  Uri server,
  Future<T> Function(ServerApi api) action, {
  void Function(ServerError error)? onRefused,
}) => frame.request<T, ServerApi>(
  context,
  server,
  action,
  onRefused: (reason) => onRefused?.call(errorByName(reason)),
);
