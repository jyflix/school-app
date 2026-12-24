import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'map_ink.dart';
import 'map_names.dart';
import 'place_labels.dart';
import 'route_shape.dart';
import 'town.dart';

/// Everything about a map that changes only with its size, its routes or the
/// text size: the zoom, and where each name goes.
class MapLayout {
  MapLayout._({
    required this.town,
    required this.zoom,
    required this.focus,
    required this.reach,
    required this.scaler,
    required this.shapes,
    required this.names,
    required this.places,
    required this.markers,
  });

  /// Lays out [trips] in a map of [size]. [follow] is a map that moves with the
  /// bus, which shows less of the town, larger. [homes] are the stops to flag, and
  /// [corner] is what a button covers at the top right.
  factory MapLayout.of(
    BuildContext context, {
    required Size size,
    required EdgeInsets insets,
    required List<Trip> trips,
    required bool follow,
    required Map<String, Person> homes,
    required Size corner,
    required TextScaler scaler,
  }) {
    final transport = context.read<TransportStore>();
    final town = Town.of(transport.routes);
    final shapes = [
      for (final t in trips) RouteShape.through(transport.stopsFor(t)),
    ];
    final bounds = shapes
        .map((s) => s.bounds)
        .reduce((a, b) => a.expandToInclude(b));
    final open = insets.deflateRect(Offset.zero & size);

    // Set the names once; every zoom tried below reuses them.
    final names = <MapName>[];
    final spots = <({Offset at, _Mark mark, List<Size> sizes})>[];
    void add(MapName name, Offset at, _Mark mark) {
      names.add(name);
      spots.add((
        at: at,
        mark: mark,
        sizes: name.measure(
          context.type,
          context.colors,
          MapInk.of(context.colors).land,
          scaler,
        ),
      ));
    }

    final school = transport.route(trips.first.routeId).stops.last;
    add(MapName(school.name, bold: true), town.school, .school);
    for (final t in trips) {
      final route = transport.route(t.routeId);
      if (trips.length > 1) {
        add(MapName(route.name, bold: true), placeOf(route.stops.first), .end);
        continue;
      }
      for (final s in route.stops) {
        if (s.id == school.id) continue;
        add(MapName(s.name, person: homes[s.id]), placeOf(s), .stop);
      }
    }

    final words = Simulated.measure(context, scaler);

    /// Tries one zoom with the route moved [shift] pixels from the middle.
    ({double cost, MapLayout Function() build}) attempt(
      double scale,
      Offset shift, {
      bool brief = false,
    }) {
      final zoom = MapZoom(scale);
      final focus = bounds.center - shift / scale;
      // A map that moves has no edges to keep names inside.
      final view = follow ? null : (zoom.place(focus) - open.center) & size;
      final markers = [for (final s in spots) zoom.place(s.at)];
      final caption = view == null
          ? null
          : Rect.fromLTWH(
              view.left + 10,
              view.bottom - insets.bottom - 8 - words.height,
              words.width,
              words.height,
            ).inflate(3);
      final placed = placeLabels(
        [
          for (final (i, s) in spots.indexed)
            LabelSpot(
              at: markers[i],
              // When there is no other way, a flag goes without its name and
              // the school without its label. Both still have their own mark.
              sizes: brief
                  ? [...s.sizes, if (s.mark == .school) Size.zero]
                  : names[i].inFull(s.sizes),
              clear: switch (s.mark) {
                .school => zoom.school * .62 + 1,
                .end => zoom.road * .6,
                .stop => zoom.stop * 1.28 + 2.4,
              },
            ),
        ],
        roads: [
          for (final s in shapes)
            [
              for (var i = 0; i < s.points.length; i += 3)
                zoom.place(s.points[i]),
              // A bus at the first stop reaches past the end of the road.
              for (var past = .1; past <= .55; past += .15) ...[
                zoom.place(s.at(-past * zoom.bus / scale)),
                zoom.place(s.at(s.length + past * zoom.bus / scale)),
              ],
            ],
        ],
        roadside: math.max(zoom.kerb, zoom.bus * .46) / 2 + 3.5,
        avoid: [
          if (view != null) ...[
            Rect.fromLTRB(
              view.right - corner.width,
              view.top,
              view.right,
              view.top + corner.height,
            ),
          ],
          ?caption,
        ],
        within: view == null ? null : insets.deflateRect(view).deflate(8),
      );
      // A stop under the caption, or the school, is worse than any odd label.
      final hidden = caption == null
          ? 0
          : markers.where((m) => distanceTo(caption, m) < zoom.stop).length;
      return (
        cost: placed == null ? double.infinity : placed.cost + hidden * 150,
        build: () => MapLayout._(
          town: town,
          zoom: zoom,
          focus: focus,
          // Room to spare all round, for when the camera moves in or out.
          reach: bounds.inflate(size.longestSide * .6 / scale + 200),
          scaler: scaler,
          shapes: shapes,
          names: placed == null ? const [] : names,
          places: placed?.labels ?? const [],
          markers: markers,
        ),
      );
    }

    if (follow) {
      final scale = (size.width / 640).clamp(.56, .92);
      final full = attempt(scale, Offset.zero);
      if (full.cost.isFinite) return full.build();
      return attempt(scale, Offset.zero, brief: true).build();
    }

    final fit = math
        .min(
          (open.width - 64) / math.max(1, bounds.width),
          (open.height - 78) / math.max(1, bounds.height),
        )
        .clamp(.12, .78);
    // Usually the names fit at the first try. On a small map it can help to move
    // the route aside, or to stand back a little.
    for (final brief in const [false, true]) {
      for (final step in const [1.0, .93, .86]) {
        final scale = fit * step;
        final spare = Size(
          math.max(0, open.width - bounds.width * scale - 48) / 2,
          math.max(0, open.height - bounds.height * scale - 48) / 2,
        );
        var best = attempt(scale, Offset.zero, brief: brief);
        var cost = best.cost;
        if (cost < 14 * names.length) return best.build();
        for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
          for (final share in const [.5, 1.0]) {
            final shift = Offset(spare.width * dx, spare.height * dy) * share;
            if (shift.distance < 4) continue;
            final other = attempt(scale, shift, brief: brief);
            final its = other.cost + share * 12;
            if (its >= cost) continue;
            best = other;
            cost = its;
          }
        }
        if (cost.isFinite) return best.build();
      }
    }
    return attempt(fit, Offset.zero).build();
  }

  /// The names on a map are also in a list on every page that has one, so on the
  /// map they stop growing before they crowd out the road.
  static const maxText = 1.35;

  final Town town;
  final MapZoom zoom;

  /// The place in the town that is centred when the whole route is shown.
  final Offset focus;

  /// The part of the town that can come into view.
  final Rect reach;
  final TextScaler scaler;

  /// Each route in the order its trip drives it.
  final List<RouteShape> shapes;
  final List<MapName> names;
  final List<PlacedLabel> places;
  final List<Offset> markers;

  /// How far short of the school a bus halts, in town units, so that both show.
  double get schoolGap => (zoom.bus / 2 + zoom.school / 2 + 4) / zoom.scale;

  void dispose() {
    for (final n in names) {
      n.dispose();
    }
  }
}

enum _Mark { school, end, stop }
