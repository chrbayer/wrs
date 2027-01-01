import 'package:material_ui/material_ui.dart';
import 'package:turn_frame_app/turn_frame_app.dart';

import 'l10n/app_localizations.dart';
import 'sound/sounds.dart';
import 'version.dart';

/// Everything that can be switched on and off on this device.
abstract final class Toggles {
  /// The small map in the corner.
  static const overview = Toggle('setting.overview');

  /// Everything that can be heard.
  static const sound = Toggle('setting.sound');

  /// Before a game, and during it.
  static const music = Toggle('setting.music');
  static const ambience = Toggle('setting.ambience');

  static const all = [overview, sound, music, ambience];
}

/// How loud something is on this device.
abstract final class Levels {
  static const effects = Level('volume.effects');
  static const music = Level('volume.music');
  static const ambience = Level('volume.ambience');

  static const all = [effects, music, ambience];
}

/// Dark, as space is, unless the player wants something else.
const appLook = LookChoice('setting.look', initially: LookChoice.dark);

Future<void> openSettings(
  BuildContext context,
  Settings settings,
  GameSounds sounds,
) => SettingsSheet.open(
  context,
  changes: settings,
  sections: (context) {
    final l = AppLocalizations.of(context);
    return [
      SettingsSection(FrameLocalizations.of(context).look, [
        LookSetting(settings, appLook),
      ]),
      SettingsSection(l.settingsMap, [
        SettingSwitch(
          settings,
          Toggles.overview,
          title: l.overview,
          hint: l.overviewHint,
        ),
      ]),
      SettingsSection(l.settingsSound, [
        SettingSwitch(settings, Toggles.sound, title: l.sound),
        SettingSlider(
          settings,
          Levels.effects,
          name: l.soundEffects,
          enabled: settings[Toggles.sound],
          onDone: () => sounds.play(Sound.fighters),
        ),
        SettingSwitch(
          settings,
          Toggles.ambience,
          title: l.ambience,
          hint: l.ambienceHint,
        ),
        SettingSlider(
          settings,
          Levels.ambience,
          name: l.volume,
          enabled: settings[Toggles.sound] && settings[Toggles.ambience],
        ),
        if (sounds.music.has(Tracks.title)) ...[
          SettingSwitch(settings, Toggles.music, title: l.titleMusic),
          SettingSlider(
            settings,
            Levels.music,
            name: l.volume,
            enabled: settings[Toggles.sound] && settings[Toggles.music],
          ),
        ],
      ]),
      ...AlertSwitch.section(context),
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
