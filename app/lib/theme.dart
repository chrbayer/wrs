import 'package:material_ui/material_ui.dart';
import 'package:turn_frame_app/turn_frame_app.dart' show frameTheme;

const _playerColors = [
  Color(0xFF4DA3FF),
  Color(0xFFFF6B5E),
  Color(0xFF5BD66F),
  Color(0xFFFFD54A),
];

const neutralColor = Color(0xFF8A93A3);

/// For what the player had better look after.
Color warningOf(BuildContext context) =>
    _isLight(context) ? const Color(0xFF9A4A00) : const Color(0xFFFFA64D);
const space = Color(0xFF070B14);

Color colorOf(int? player) =>
    player == null ? neutralColor : _playerColors[player];

/// The same colour on the pages of the app. Those made for the dark map would
/// hardly be seen on a light page.
Color markOf(BuildContext context, int? player) => _isLight(context)
    ? Color.lerp(colorOf(player), Colors.black, 0.35)!
    : colorOf(player);

bool _isLight(BuildContext context) =>
    Theme.of(context).brightness == Brightness.light;

ThemeData appTheme(Brightness brightness) {
  final seeded = ColorScheme.fromSeed(
    seedColor: const Color(0xFF2B6CB0),
    brightness: brightness,
  );
  final colors = brightness == Brightness.dark
      ? seeded.copyWith(
          surface: const Color(0xFF0D1422),
          surfaceContainerLow: const Color(0xFF18233A),
          surfaceContainer: const Color(0xFF1C2943),
        )
      : seeded.copyWith(
          surface: const Color(0xFFF5F8FD),
          surfaceContainerLow: const Color(0xFFE5ECF7),
          surfaceContainer: const Color(0xFFE0E8F5),
        );
  return frameTheme(colors);
}
