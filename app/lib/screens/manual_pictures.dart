import 'package:material_ui/material_ui.dart';
import 'package:wrs_core/wrs_core.dart';

import '../l10n/app_localizations.dart';
import '../map/camera.dart';
import '../map/map_painter.dart';
import '../session/game_session.dart' show Seat;
import '../texts.dart';
import '../theme.dart';
import 'manual_screen.dart' show Chapter;
import 'ships.dart';

/// What a chapter of the manual is about. Maps are drawn as in a game, and
/// numbers come from the rules, so no picture can be out of date.
class ManualPicture extends StatelessWidget {
  const ManualPicture(
    this.chapter, {
    super.key,
    this.basic = false,
    this.uprisings = true,
  });

  final Chapter chapter;

  /// Whether only the basic rules are explained.
  final bool basic;
  final bool uprisings;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final panels = switch (chapter) {
      Chapter.rules => _Ships(basic: basic),
      Chapter.opponents => _Opponents(basic: basic),
      Chapter.online => const _Online(),
      _ => null,
    };
    if (panels == null) return _map(l);
    // In space it is dark, whatever the page looks like.
    return Theme(data: appTheme(Brightness.dark), child: panels);
  }

  Widget _map(AppLocalizations l) {
    final scene = _sceneOf(chapter, l);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        ExcludeSemantics(child: _Map(scene)),
        Text(scene.caption, style: const TextStyle(fontSize: 13)),
      ],
    );
  }

  _Scene _sceneOf(Chapter chapter, AppLocalizations l) {
    switch (chapter) {
      case Chapter.goal:
        return _Scene(
          l.picGoal,
          stars: [
            _star(0, 'Sol', 0, 100, 0, 5, 42),
            _star(1, 'Vega', 130, 10, 0, 3, 12),
            _star(2, 'Rigel', 150, 200, 0, 2, 9),
            _star(3, 'Mira', 310, 105, null, 4, 14),
            _star(4, 'Deneb', 470, 0, 1, 3, 18),
            _star(5, 'Altair', 600, 60, 1, 4, 30),
            _star(6, 'Castor', 460, 210, 2, 2, 11),
            _star(7, 'Spica', 610, 200, 2, 4, 26),
          ],
        );
      case Chapter.round:
        return _Scene(
          uprisings ? l.picRound : l.picRoundBasic,
          stars: [
            _star(0, 'Sol', 0, 90, 0, 3, 8),
            _star(1, 'Vega', 190, 0, 0, 4, 16),
            if (uprisings) _star(2, 'Rigel', 210, 190, 0, 2, 5),
            _star(3, 'Mira', 500, 90, 1, 3, 12),
          ],
          fleets: [_fleet(0, 1, 24, 0, 2), _fleet(1, 3, 30, 1, 1)],
          battles: {3, if (uprisings) 2},
          numbers: {0: 1, 1: 2, if (uprisings) 2: 3, 3: uprisings ? 4 : 3},
        );
      case Chapter.controls:
        return _Scene(
          l.picControls,
          stars: [
            _star(0, 'Sol', 0, 80, 0, 4, 32),
            _star(1, 'Mira', 330, 30, null, 3, 9),
            _star(2, 'Vega', 300, 190, 0, 2, 6),
          ],
          selected: 0,
          target: 1,
          numbers: const {0: 1, 1: 2},
        );
      case Chapter.production:
        return _Scene(
          basic ? l.picProductionBasic : l.picProduction,
          stars: [
            _star(0, l.fighters, 0, 0, 0, 4, 20),
            _star(1, l.upgrade, 190, 0, 0, 3, 8, .upgrade, 2),
            if (!basic) ...[
              _star(2, l.bombers, 380, 0, 0, 3, 6, .bombers, 1),
              _star(3, l.battery, 570, 0, 0, 3, 9, .battery, 2, 3),
            ],
          ],
        );
      case Chapter.fleets:
        return _Scene(
          l.picFleets,
          stars: [
            _star(0, 'Sol', 0, 40, 0, 4, 10, .fighters, 0, 0, 1),
            _star(1, 'Vega', 220, 170, 0, 3, 25),
            _star(2, 'Mira', 500, 20, null, 3, 11),
          ],
          fleets: [_fleet(1, 2, 18, 1, 2)],
        );
      case Chapter.battle:
        const sent = Force(fighters: 26), there = Force(fighters: 20);
        return _Scene(
          l.picBattle(sent.total, there.total, winChance(sent, there)),
          stars: [
            _star(0, 'Sol', 0, 60, 0, 4, 12),
            _star(1, 'Mira', 400, 60, 1, 3, there.fighters),
          ],
          fleets: [_fleet(0, 1, sent.fighters, 1, 1)],
          battles: {1},
        );
      case Chapter.bombers:
        const there = Force(fighters: 20), many = Force(fighters: 36);
        // As expensive as the other ones.
        final mixed = Force(
          fighters: many.fighters - 8 * Rules.bomberRounds,
          bombers: 8,
        );
        const guns = 4;
        return _Scene(
          l.picBombers(
            many.total,
            winChance(many, there, batteries: guns),
            mixed.fighters,
            mixed.bombers,
            winChance(mixed, there, batteries: guns),
          ),
          stars: [
            _star(0, 'Sol', 0, 60, 0, 4, 12),
            _star(1, 'Mira', 400, 60, 1, 4, 20, null, 0, guns),
          ],
          fleets: [
            Fleet(
              owner: 0,
              from: 0,
              to: 1,
              force: mixed,
              departed: 4,
              arrives: 7,
            ),
          ],
        );
      case Chapter.fog:
        return _Scene(
          l.picFog,
          fog: true,
          stars: [
            _star(0, 'Sol', 0, 60, 0, 4, 30),
            _star(1, 'Vega', 170, 170, null, 2, null),
            _star(2, 'Mira', 470, 40, 1, 3, 20, null, 0, 0, null, false),
          ],
          blips: const [
            Blip(
              owner: 1,
              size: BlipSize.medium,
              x: 180,
              y: 10,
              before: (x: 320, y: 20),
            ),
          ],
        );
      case Chapter.uprisings:
        return _Scene(
          l.picUprisings,
          stars: [
            _star(0, 'Sol', 0, 60, 0, 5, 40),
            _star(1, 'Vega', 200, 0, 0, 4, 20, .fighters, 0, 5),
            _star(2, 'Rigel', 230, 170, null, 3, 7),
            _star(3, 'Deneb', 460, 60, 1, 2, 9),
          ],
          battles: {2},
        );
      case Chapter.pacts:
        return _Scene(
          l.picPacts,
          stars: [
            _star(0, 'Sol', 0, 0, 0, 4, 12),
            _star(1, 'Vega', 0, 190, 2, 4, 15),
            _star(2, 'Mira', 420, 95, 1, 4, 35),
          ],
          fleets: [_fleet(0, 2, 28, 1, 1), _fleet(1, 2, 24, 1, 1, owner: 2)],
        );
      case Chapter.rules || Chapter.opponents || Chapter.online:
        throw ArgumentError.value(chapter, 'chapter', 'has no map');
    }
  }

  static StarView _star(
    int id,
    String name,
    int x,
    int y,
    int? owner,
    int rate,
    int? ships, [
    Production? production,
    int progress = 0,
    int batteries = 0,
    int? transferTo,
    bool inSight = true,
  ]) => StarView(
    id: id,
    name: name,
    // Away from the edge of the map, which would keep it out of the middle.
    x: x + 400,
    y: y + 150,
    owner: owner,
    rate: rate,
    inSight: inSight,
    batteries: batteries,
    force: ships == null ? null : Force(fighters: ships),
    counted: inSight ? null : 2,
    production: production,
    progress: progress,
    transfer: transferTo == null ? null : Transfer(transferTo, keep: 10),
  );

  /// A fleet that left [gone] rounds ago and needs [left] more.
  static Fleet _fleet(
    int from,
    int to,
    int ships,
    int gone,
    int left, {
    int owner = 0,
  }) => Fleet(
    owner: owner,
    from: from,
    to: to,
    force: Force(fighters: ships),
    departed: _Scene.round - gone,
    arrives: _Scene.round + left,
  );
}

class _Scene {
  const _Scene(
    this.caption, {
    required this.stars,
    this.fleets = const [],
    this.blips = const [],
    this.battles = const {},
    this.numbers = const {},
    this.selected,
    this.target,
    this.fog = false,
  });

  static const round = 5;

  final String caption;
  final List<StarView> stars;
  final List<Fleet> fleets;
  final List<Blip> blips;
  final Set<int> battles;

  /// Beside stars, as in the text.
  final Map<int, int> numbers;
  final int? selected, target;
  final bool fog;

  PlayerView get view => PlayerView(
    player: 0,
    config: ViewConfig(
      3,
      GalaxySize.small,
      Victory.conquest,
      fog,
      Balance.standard,
      true,
      true,
      rules: RuleSet.standard,
    ),
    round: round,
    stars: {for (final s in stars) s.id: s},
    fleets: fleets,
    blips: [
      for (final b in blips)
        Blip(
          owner: b.owner,
          size: b.size,
          x: b.x + 400,
          y: b.y + 150,
          before: switch (b.before) {
            (:final x, :final y) => (x: x + 400, y: y + 150),
            null => null,
          },
        ),
    ],
    alive: const [true, true, true],
    totalRate: 1,
    deeds: const Deeds(),
  );
}

/// A small map to look at only.
class _Map extends StatefulWidget {
  const _Map(this.scene);
  final _Scene scene;

  @override
  State<_Map> createState() => _MapState();
}

class _MapState extends State<_Map> {
  final _camera = MapCamera()..overview = false;

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scene = widget.scene, colors = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: AspectRatio(
        aspectRatio: 2.1,
        child: LayoutBuilder(
          builder: (context, constraints) {
            _camera
              ..resize(constraints.biggest)
              ..frame(scene.stars);
            return Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: MapPainter(
                      view: scene.view,
                      camera: _camera,
                      selected: scene.selected,
                      target: scene.target,
                      battles: scene.battles,
                      goals: const {},
                    ),
                  ),
                ),
                for (final star in scene.stars)
                  if (scene.numbers[star.id] case final number?)
                    Positioned.fromRect(
                      rect: Rect.fromCircle(
                        center:
                            _camera.toScreen(star.x, star.y) -
                            const Offset(25, 25),
                        radius: 11,
                      ),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.primary,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            '$number',
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                              color: colors.onPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The two kinds of ships with their values.
class _Ships extends StatelessWidget {
  const _Ships({required this.basic});
  final bool basic;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    Widget ship(
      String name, {
      required bool bomber,
      required List<(String, int)> values,
    }) => _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          ExcludeSemantics(
            child: SizedBox(height: 74, child: ShipPicture(bomber: bomber)),
          ),
          Text(name, style: Theme.of(context).textTheme.titleMedium),
          for (final (label, percent) in values)
            MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 3,
                children: [
                  Text('$label: $percent %', style: _small),
                  ExcludeSemantics(
                    child: LinearProgressIndicator(
                      value: percent / 200,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
    return _Row([
      ship(
        l.fighters,
        bomber: false,
        values: [
          (l.shipCost, 100),
          (l.shipAttack, 100),
          (l.shipDefence, 100),
          (l.shipSpeed, 100),
        ],
      ),
      if (!basic)
        ship(
          l.bombers,
          bomber: true,
          values: [
            (l.shipCost, 100 * Rules.bomberRounds),
            (l.shipAttack, Rules.bomberAttack),
            (l.shipDefence, Rules.bomberDefense),
            (
              l.shipSpeed,
              (100 * Rules.bomberSpeed / Rules.fighterSpeed).round(),
            ),
          ],
        ),
    ]);
  }
}

class _Opponents extends StatelessWidget {
  const _Opponents({required this.basic});
  final bool basic;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return _Row([
      for (final (i, (seat, icon)) in const [
        (Seat.balanced, Icons.balance),
        (Seat.rush, Icons.bolt),
        (Seat.fortress, Icons.fort_outlined),
        (Seat.economy, Icons.trending_up),
      ].indexed)
        if (!basic || seat != Seat.fortress)
          _Panel(
            child: Column(
              spacing: 6,
              children: [
                Icon(icon, size: 34, color: colorOf(i)),
                Text(
                  l.seatName(seat),
                  textAlign: TextAlign.center,
                  style: _small,
                ),
              ],
            ),
          ),
    ], min: 100);
  }
}

/// Everybody has their own device, and only the server knows all plans.
class _Online extends StatelessWidget {
  const _Online();

  @override
  Widget build(BuildContext context) {
    final line = Theme.of(context).colorScheme.outline;
    return ExcludeSemantics(
      child: _Panel(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Icon(Icons.smartphone, size: 44, color: colorOf(0)),
            Icon(Icons.sync_alt, color: line),
            const Icon(Icons.public, size: 56),
            Icon(Icons.sync_alt, color: line),
            Column(
              spacing: 8,
              children: [
                Icon(Icons.laptop, size: 44, color: colorOf(1)),
                Icon(Icons.tablet_android, size: 44, color: colorOf(2)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

const _small = TextStyle(fontSize: 13);

class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: space,
    borderRadius: BorderRadius.circular(10),
    child: Padding(padding: const EdgeInsets.all(12), child: child),
  );
}

/// Beside each other, or in several lines if there is no room.
class _Row extends StatelessWidget {
  const _Row(this.children, {this.min = 140});
  final List<Widget> children;

  /// How wide each of them has to be, for texts of usual size.
  final double min;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const gap = 8.0;
      final needed = MediaQuery.textScalerOf(context).scale(min);
      final fit = ((constraints.maxWidth + gap) / (needed + gap)).floor().clamp(
        1,
        children.length,
      );
      // Two and two look better than three and one.
      final columns = fit < children.length && fit > 2 ? 2 : fit;
      final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final c in children)
            SizedBox(width: width.floorToDouble().clamp(0, 260), child: c),
        ],
      );
    },
  );
}
