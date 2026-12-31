import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n/app_localizations.dart';
import 'screens/home_screen.dart';
import 'session/save_store.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // The right mouse button sends ships.
  if (kIsWeb) unawaited(BrowserContextMenu.disableContextMenu());
  runApp(WrsApp(store: SaveStore(PreferencesStorage())));
}

class WrsApp extends StatelessWidget {
  const WrsApp({super.key, required this.store, this.locale});

  final SaveStore store;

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
    home: HomeScreen(store: store),
  );
}
