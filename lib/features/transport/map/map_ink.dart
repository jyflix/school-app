import 'dart:ui';

import '../../../core/core.dart';
import 'town.dart';

/// The map's colours, mixed from the palette so it belongs on the page it is on.
class MapInk {
  factory MapInk.of(Palette p) => p.isDark
      ? MapInk._(
          land: p.surface,
          street: Color.lerp(p.surface, p.ink, .075)!,
          house: Color.lerp(p.surface, p.ink, .12)!,
          houseDark: Color.lerp(p.surface, p.ink, .17)!,
          water: p.tint(p.series[0], .2),
          shallows: p.tint(p.series[0], .08),
          park: p.tint(p.good, .1),
          tree: p.tint(p.good, .26),
          treeTop: p.tint(p.good, .36),
          kerb: p.canvas,
          road: Color.lerp(p.surface, p.ink, .34)!,
          line: Color.lerp(p.surface, p.ink, .68)!,
        )
      : MapInk._(
          land: Color.lerp(p.canvas, p.accent, .075)!,
          street: p.canvas,
          house: Color.lerp(p.wash, p.ink, .06)!,
          houseDark: Color.lerp(p.wash, p.ink, .11)!,
          water: p.tint(p.series[0], .27),
          shallows: p.tint(p.series[0], .15),
          park: p.tint(p.good, .17),
          tree: p.tint(p.good, .38),
          treeTop: p.tint(p.good, .5),
          kerb: p.canvas,
          road: Color.lerp(p.wash, p.ink, .27)!,
          line: p.canvas,
        );

  const MapInk._({
    required this.land,
    required this.street,
    required this.house,
    required this.houseDark,
    required this.water,
    required this.shallows,
    required this.park,
    required this.tree,
    required this.treeTop,
    required this.kerb,
    required this.road,
    required this.line,
  });

  final Color land;
  final Color street;
  final Color house;
  final Color houseDark;
  final Color water;
  final Color shallows;
  final Color park;
  final Color tree;
  final Color treeTop;
  final Color kerb;
  final Color road;

  /// The dashes down the middle of the road.
  final Color line;
}

/// Sizes at one zoom. Roads, stops and buses grow with the map, within limits
/// that keep them clear on a small phone and calm on a tablet.
class MapZoom {
  const MapZoom(this.scale);

  /// Pixels per town unit.
  final double scale;

  double get road => (35 * scale).clamp(13.0, 21.0);
  double get kerb => road + 6;
  double get bus => (88 * scale).clamp(33.0, 54.0);
  double get stop => (17 * scale).clamp(6.5, 10.0);

  /// Across the school's badge.
  double get school => (52 * scale).clamp(26.0, 36.0);

  /// The whole land at this zoom.
  Size get layer => Town.land.size * scale;

  /// From town units to pixels on the layer.
  Offset place(Offset town) => (town - Town.land.topLeft) * scale;

  @override
  bool operator ==(Object other) => other is MapZoom && other.scale == scale;

  @override
  int get hashCode => scale.hashCode;
}
