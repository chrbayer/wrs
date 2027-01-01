import 'dart:async';

import 'package:turn_frame_app/turn_frame_app.dart';
import 'package:wrs_core/wrs_core.dart';

import '../settings.dart';

/// Every short sound; the files in assets/sounds have the same names.
enum Sound {
  select,
  order,
  undo,
  route,
  fighters,
  bombers,
  round,
  battle,
  bombard,
  batteries,
  built,
  capture,
  alarm,
  uprising,
  pact,
  parting,
  radar,
  out,
  victory,
  defeat,
}

/// What goes on and on; the files in assets/music have the same names.
abstract final class Tracks {
  /// The music of the start page.
  static const title = Track('title', on: Toggles.music, level: Levels.music);

  static const space = _Scene('space'),
      unknown = _Scene('void'),
      wind = _Scene('wind');
  static const yard = _Scene('yard'), heavy = _Scene('heavy');
  static const growth = _Scene('growth'), weapons = _Scene('weapons');
  static const foreign = _Scene('foreign');

  static const all = [
    title,
    space,
    unknown,
    wind,
    yard,
    heavy,
    growth,
    weapons,
    foreign,
  ];
}

class _Scene extends Track {
  const _Scene(super.name)
    : super(on: Toggles.ambience, level: Levels.ambience);
}

/// The one place that makes noise. Silent until [start] was called, so tests
/// need no sound card.
class GameSounds {
  GameSounds(Settings settings)
    : effects = SoundEffects(
        settings,
        on: Toggles.sound,
        level: Levels.effects,
      ),
      music = Music(
        settings,
        on: Toggles.sound,
        tracks: Tracks.all,
        title: Tracks.title,
      );

  final SoundEffects effects;
  final Music music;

  Future<void> start() async {
    await effects.start();
    await music.start();
  }

  void play(Sound sound, {double loudness = 1}) =>
      effects.play(sound.name, loudness: loudness);

  /// [command] was given. Many ships are louder than a few.
  void playCommand(Command command) {
    switch (command) {
      case SendFleet(:final force):
        double loud(int ships) => (0.45 + ships / 60).clamp(0.45, 1);
        if (force.fighters > 0) {
          play(Sound.fighters, loudness: loud(force.fighters));
        }
        if (force.bombers > 0) {
          play(Sound.bombers, loudness: loud(3 * force.bombers));
        }
      case SetTransfer(:final transfer):
        play(transfer == null ? Sound.undo : Sound.route);
      case SetProduction() || OfferPact():
        play(Sound.order);
      case RevokeOffer() || EndPact():
        play(Sound.undo);
    }
  }

  /// What can be heard of a round, one after another.
  void playReport(List<GameEvent> events, PlayerView view) {
    // Also keeps tests from waiting for timers.
    if (effects.output == null) return;
    for (final (i, sound) in soundsOf(events, view).indexed) {
      Timer(Duration(milliseconds: 450 + 900 * i), () => play(sound));
    }
  }
}

/// The most important noise of a round, and then how it ended for the player.
List<Sound> soundsOf(List<GameEvent> events, PlayerView view) {
  final me = view.player;
  final heard = <Sound>{};
  for (final e in events) {
    switch (e) {
      case Battle(:final stages):
        final bombers = stages.any((s) => s.attackers.bombers > 0);
        final shot = stages.any((s) => !s.shotDown.isEmpty);
        heard.add(
          bombers
              ? Sound.bombard
              : shot
              ? Sound.batteries
              : Sound.battle,
        );
        final first = stages.first;
        final before = first.defender;
        if (before == me && e.holder != me) heard.add(Sound.alarm);
        if (before != me && e.holder == me) heard.add(Sound.capture);
      case Uprising(:final free):
        heard.add(Sound.uprising);
        if (free) heard.add(Sound.alarm);
      case PactNews(:final change):
        heard.add(switch (change) {
          PactChange.made || PactChange.offered => Sound.pact,
          PactChange.turnedDown ||
          PactChange.ending ||
          PactChange.over => Sound.parting,
        });
      case PlayerOut():
        heard.add(Sound.out);
      case Upgraded() || Fortified() || Gift():
        heard.add(Sound.built);
      case TurnedBack():
        break;
    }
  }
  if (view.blips.any((b) => b.before == null)) heard.add(Sound.radar);
  Sound? first(List<Sound> order) => order.where(heard.contains).firstOrNull;
  return [
    ?first(const [
      Sound.bombard,
      Sound.batteries,
      Sound.battle,
      Sound.uprising,
    ]),
    ?first(const [
      Sound.alarm,
      Sound.out,
      Sound.capture,
      Sound.parting,
      Sound.pact,
      Sound.radar,
      Sound.built,
    ]),
  ];
}
