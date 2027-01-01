import 'package:material_ui/material_ui.dart';
import 'package:turn_frame_app/turn_frame_app.dart';

import 'l10n/app_localizations.dart';
import 'version.dart';

/// Everything that can be switched on and off on this device.
abstract final class Toggles {
  /// The small map in the corner.
  static const overview = Toggle('setting.overview');

  static const all = [overview];
}

Future<void> openSettings(BuildContext context, Settings settings) =>
    SettingsSheet.open(
      context,
      changes: settings,
      sections: (context) {
        final l = AppLocalizations.of(context);
        return [
          SettingsSection(l.settingsMap, [
            SettingSwitch(
              settings,
              Toggles.overview,
              title: l.overview,
              hint: l.overviewHint,
            ),
          ]),
          SettingsSection(l.settingsApp, [
            LicensesTile(
              name: l.appTitle,
              version: appVersion,
              legalese: l.legalese(sourceCode),
              hint: l.licensesHint,
            ),
          ]),
        ];
      },
    );
