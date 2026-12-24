import 'dart:math' as math;
import 'dart:ui';

/// A name to put beside a point on the map.
class LabelSpot {
  const LabelSpot({required this.at, required this.sizes, this.clear = 9});

  /// The marker it belongs to.
  final Offset at;

  /// Ways the name can be set, best first: on one line, then on two.
  final List<Size> sizes;

  /// Radius of the marker, which every name keeps out of.
  final double clear;
}

/// Where a name ended up, and which of its sizes was used.
typedef PlacedLabel = ({Rect box, int size});

/// Every name in its place. [cost] is lower the closer they are to their markers.
typedef Placement = ({List<PlacedLabel> labels, double cost});

typedef _Option = ({PlacedLabel label, double cost});

/// Finds a place for every name so that none touches a road, a marker, an
/// [avoid] box or another name, and each sits as close to its own marker as the
/// others allow.
///
/// All of it is in the pixels of the map. [roads] are close-set points along the
/// middle of each road and [roadside] is how far from them a name must stay.
/// Returns null when there is no such arrangement, so the caller can move the map
/// and try again.
Placement? placeLabels(
  List<LabelSpot> spots, {
  required List<List<Offset>> roads,
  required double roadside,
  List<Rect> avoid = const [],
  Rect? within,
}) {
  final options = [
    for (final spot in spots)
      _options(spot, spots, roads, roadside, avoid, within),
  ];
  if (options.any((o) => o.isEmpty)) return null;

  // The hardest names go first; the rest work round them.
  final order = [for (var i = 0; i < spots.length; i++) i]
    ..sort((a, b) => options[a].length.compareTo(options[b].length));
  // The least the names from the nth on can cost, to give up on a line early.
  final least = List<double>.filled(order.length + 1, 0);
  for (var n = order.length - 1; n >= 0; n--) {
    least[n] = least[n + 1] + options[order[n]].first.cost;
  }

  final chosen = List<PlacedLabel?>.filled(spots.length, null);
  List<PlacedLabel>? best;
  var bestCost = double.infinity;
  var tries = 0;

  void place(int n, double cost) {
    if (n == order.length) {
      best = [for (final c in chosen) c!];
      bestCost = cost;
      return;
    }
    final i = order[n];
    for (final o in options[i]) {
      if (cost + o.cost + least[n + 1] >= bestCost) return;
      if (++tries > _patience) return;
      final box = o.label.box.inflate(3);
      if (chosen.any((c) => c != null && c.box.overlaps(box))) continue;
      chosen[i] = o.label;
      place(n + 1, cost + o.cost);
      chosen[i] = null;
    }
  }

  place(0, 0);
  return best == null ? null : (labels: best!, cost: bestCost);
}

/// How many arrangements to look at before settling for the best so far.
const _patience = 12000;

/// Every free place for one name, best first.
List<_Option> _options(
  LabelSpot spot,
  List<LabelSpot> all,
  List<List<Offset>> roads,
  double roadside,
  List<Rect> avoid,
  Rect? within,
) {
  final found = <_Option>[];
  for (final (n, size) in spot.sizes.indexed) {
    for (var ring = 0; ring < 7; ring++) {
      final gap = spot.clear + 4 + ring * 5;
      for (var a = 0; a < 24; a++) {
        final angle = a * math.pi / 12;
        final dx = math.cos(angle), dy = math.sin(angle);
        final box = Rect.fromCenter(
          center:
              spot.at +
              Offset(dx * (gap + size.width / 2), dy * (gap + size.height / 2)),
          width: size.width,
          height: size.height,
        );
        if (within != null &&
            (box.left < within.left ||
                box.top < within.top ||
                box.right > within.right ||
                box.bottom > within.bottom)) {
          continue;
        }
        if (avoid.any(box.inflate(2).overlaps)) continue;
        if (all.any((s) => distanceTo(box, s.at) < s.clear + 3)) continue;
        if (_hitsRoad(box, roads, roadside)) continue;
        final own = distanceTo(box, spot.at);
        // A name nearer to another stop than to its own would mislead.
        final astray = all.any(
          (s) => s != spot && distanceTo(box, s.at) < own + 6,
        );
        // Straight beside the marker reads best, then above or below it.
        final tilt = dy.abs() < .01
            ? 0.0
            : dx.abs() < .01
            ? 3.0
            : 5.0;
        found.add((
          label: (box: box, size: n),
          cost: own - spot.clear + tilt + n * 8 + (astray ? 60 : 0),
        ));
      }
    }
  }
  found.sort((a, b) => a.cost.compareTo(b.cost));
  return found.length > 60 ? found.sublist(0, 60) : found;
}

/// How far a point is from a box. Nothing when it is inside.
double distanceTo(Rect box, Offset p) =>
    (Offset(p.dx.clamp(box.left, box.right), p.dy.clamp(box.top, box.bottom)) -
            p)
        .distance;

bool _hitsRoad(Rect box, List<List<Offset>> roads, double roadside) {
  final near = box.inflate(roadside);
  for (final road in roads) {
    for (final p in road) {
      if (near.contains(p) && distanceTo(box, p) < roadside) return true;
    }
  }
  return false;
}
