import 'package:material_ui/material_ui.dart';

const _playerColors = [
  Color(0xFF4DA3FF),
  Color(0xFFFF6B5E),
  Color(0xFF5BD66F),
  Color(0xFFFFD54A),
];

const neutralColor = Color(0xFF8A93A3);

/// For what the player had better look after.
const warning = Color(0xFFFFA64D);
const space = Color(0xFF070B14);

Color colorOf(int? player) =>
    player == null ? neutralColor : _playerColors[player];

ThemeData appTheme() {
  final colors =
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF2B6CB0),
        brightness: Brightness.dark,
      ).copyWith(
        surface: const Color(0xFF0D1422),
        surfaceContainerLow: const Color(0xFF18233A),
      );
  return ThemeData(
    colorScheme: colors,
    scaffoldBackgroundColor: colors.surface,
  );
}
