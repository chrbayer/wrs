import 'package:wrs_core/wrs_core.dart';

/// What the player sees and has chosen at the moment.
class Situation {
  const Situation(
    this.view, {
    this.commands = const [],
    this.report = const [],
    this.selected,
    this.target,
  });

  final PlayerView view;
  final List<Command> commands;
  final List<GameEvent> report;
  final int? selected, target;

  bool get _sends => commands.any((c) => c is SendFleet);
  bool _own(bool Function(StarView) test) => view.ownStars.any(test);
}

/// A hint in an exercise. The names are part of saved games.
enum Lesson {
  // Whatever has just happened.
  failed,
  attacked,
  radar,

  // First fleet
  select,
  aim,
  send,
  endRound,
  flying,
  taken,

  // Growth
  upgrade,
  cost,
  expand,

  // Supply
  transfer,
  gather,

  // First enemy
  enemy,
  together,

  // Fog
  fog,
  sight,
  found;

  /// Whether the player has shown that they know it. All others go away when
  /// they were read.
  bool isKnown(Situation s) => switch (this) {
    select =>
      s.view.stars[s.selected]?.owner == s.view.player || aim.isKnown(s),
    aim => s.target != null || send.isKnown(s),
    send => s._sends || s.view.round > 1 && s.view.ownFleets.isNotEmpty,
    endRound => s.view.round > 1,
    flying => s.view.deeds.taken > 0,
    upgrade => s._own((o) => o.production == Production.upgrade),
    expand => s.view.deeds.taken > 1,
    transfer => s._own((o) => o.transfer != null),
    _ => false,
  };

  /// Whether it helps now.
  bool fits(Situation s) {
    final me = s.view.player;
    return switch (this) {
      failed => s.report.any(
        (e) =>
            e is Battle &&
            e.holder != me &&
            e.stages.any((stage) => stage.attacker == me),
      ),
      attacked => s.view.fleets.any(
        (f) => f.owner != me && s.view.stars[f.to]?.owner == me,
      ),
      radar => s.view.blips.isNotEmpty,
      select || aim || upgrade || transfer || enemy || together || fog => true,
      send => s.target != null,
      endRound => s._sends,
      flying => s.view.round > 1 && s.view.ownFleets.isNotEmpty,
      taken || sight => s.view.deeds.taken > 0,
      cost => s._own((o) => o.production == Production.upgrade),
      expand => s.view.round > 2,
      gather => s._own((o) => o.transfer != null),
      found => s.view.stars.values.any((o) => o.owner != null && o.owner != me),
    };
  }
}
