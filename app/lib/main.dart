import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n/app_localizations.dart';
import 'online/link_screen.dart';
import 'online/online_store.dart';
import 'screens/home_screen.dart';
import 'session/save_store.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // The right mouse button sends ships.
  if (kIsWeb) unawaited(BrowserContextMenu.disableContextMenu());
  // Shown with the licenses of all other parts.
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Weltraumschlacht',
    ], await rootBundle.loadString('assets/licenses/GPL-3.0.txt'));
  });
  runApp(WrsApp(store: SaveStore(PreferencesStorage())));
}

class WrsApp extends StatelessWidget {
  WrsApp({super.key, required this.store, this.locale});

  final SaveStore store;
  late final online = OnlineStore(store);

  /// Fixed language for tests; otherwise the device decides.
  final Locale? locale;

  @override
  Widget build(BuildContext context) => MaterialApp(
    onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
    debugShowCheckedModeBanner: false,
    theme: appTheme(),
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    // Links arrive as routes, both at the start and while the app is running.
    onGenerateInitialRoutes: (name) => [_home(), ?linkRoute(name, online)],
    onGenerateRoute: (settings) => linkRoute(settings.name, online),
    onUnknownRoute: (_) => _home(),
  );

  Route<void> _home() => MaterialPageRoute<void>(
    builder: (_) => HomeScreen(store: store, online: online),
  );
}
