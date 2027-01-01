import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:turn_frame_app/turn_frame_app.dart';
import 'package:wrs_protocol/client.dart' show errorByName, protocolVersion;

import 'l10n/app_localizations.dart';
import 'online/link_screen.dart';
import 'online/online_store.dart';
import 'screens/home_screen.dart';
import 'session/save_store.dart';
import 'settings.dart';
import 'texts.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The right mouse button sends ships.
  if (kIsWeb) unawaited(BrowserContextMenu.disableContextMenu());
  // Shown with the licenses of all other parts.
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Weltraumschlacht',
    ], await rootBundle.loadString('assets/licenses/GPL-3.0.txt'));
  });
  LicenseRegistry.addLicense(() async* {
    yield const LicenseEntryWithLineBreaks(
      ['Weltraumschlacht: music and sounds'],
      'The title music was generated with Stable Audio 3 Medium by '
      'Stability AI.\n\nAll other sounds, the pictures and the icon are '
      'computed by programs that belong to the source code.',
    );
  });
  final store = SaveStore(PreferencesStorage());
  unawaited(store.sounds.start());
  // Or it would begin dark and turn light a moment later.
  await store.settings.ready;
  final alerts = TurnAlerts.forThisDevice(
    version: protocolVersion,
    scheme: OnlineStore.scheme,
  );
  final online = OnlineStore(store, alerts: alerts);
  final navigator = GlobalKey<NavigatorState>();
  runApp(WrsApp(store: store, online: online, navigator: navigator));
  if (alerts == null) return;
  // A notification may have been tapped while the app was still starting.
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    final route = linkRoute(await alerts.earlyLink(), online);
    if (route != null) unawaited(navigator.currentState?.push(route));
  });
}

class WrsApp extends StatelessWidget {
  WrsApp({
    super.key,
    required this.store,
    OnlineStore? online,
    this.navigator,
    this.locale,
  }) : online = online ?? OnlineStore(store);

  final SaveStore store;
  final OnlineStore online;
  final GlobalKey<NavigatorState>? navigator;

  /// Fixed language for tests; otherwise the device decides.
  final Locale? locale;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store.settings,
    builder: (_, _) => _app(appLook.modeIn(store.settings)),
  );

  Widget _app(ThemeMode mode) => MaterialApp(
    onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
    debugShowCheckedModeBanner: false,
    navigatorKey: navigator,
    theme: appTheme(Brightness.light),
    darkTheme: appTheme(Brightness.dark),
    themeMode: mode,
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      FrameLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    builder: (context, child) => Frame(
      openApi: (server) => openApi(server),
      refusal: (reason) =>
          AppLocalizations.of(context).serverError(errorByName(reason)),
      publicServer: OnlineStore.publicServer,
      usualServer: online.usualServer,
      alerts: online.alerts,
      child: child!,
    ),
    // Links arrive as routes, both at the start and while the app is running.
    onGenerateInitialRoutes: (name) => [_home(), ?linkRoute(name, online)],
    onGenerateRoute: (settings) => linkRoute(settings.name, online),
    onUnknownRoute: (_) => _home(),
  );

  Route<void> _home() => MaterialPageRoute<void>(
    builder: (_) => HomeScreen(store: store, online: online),
  );
}
