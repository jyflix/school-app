import 'dart:math' as math;
import 'dart:ui';

import '../../../data/data.dart';

/// How wide and tall the town is. Every shape on the map is measured in these
/// units, whatever size the map is drawn at.
const townSize = 1000.0;

/// Where a stop is in the town.
Offset placeOf(BusStop stop) => Offset(stop.x, stop.y) * townSize;

/// A bus route as a road: one smooth curve through its stops, measured along
/// its length so a bus can drive it at an even speed.
class RouteShape {
  RouteShape._(this.points, this._along, this.stopsAt);

  /// The road for [stops], in the order they are visited.
  factory RouteShape.through(List<BusStop> stops) {
    final at = [for (final s in stops) placeOf(s)];
    if (at.length == 1) return RouteShape._(at, [0], [0]);

    // A unit direction at each stop, leaning towards the nearer neighbour so a
    // short stretch next to a long one does not loop back on itself.
    Offset direction(int i) {
      if (i == 0 || i == at.length - 1) return Offset.zero;
      final before = at[i] - at[i - 1];
      final after = at[i + 1] - at[i];
      final a = math.sqrt(math.max(1, before.distance));
      final b = math.sqrt(math.max(1, after.distance));
      final lean = before / (a * a) * b + after / (b * b) * a;
      return lean.distance < 1e-6 ? after / (b * b) : lean / lean.distance;
    }

    final points = <Offset>[at.first];
    final along = <double>[0];
    final stopsAt = <double>[0];
    for (var i = 0; i < at.length - 1; i++) {
      final from = at[i], to = at[i + 1];
      final reach = (to - from).distance * _roundness;
      var a = from + direction(i) * reach;
      var b = to - direction(i + 1) * reach;
      // The road starts and ends heading straight for the bend.
      if (i == 0) a = Offset.lerp(from, b, .5)!;
      if (i == at.length - 2) b = Offset.lerp(to, a, .5)!;
      for (var n = 1; n <= _steps; n++) {
        final p = _cubic(from, a, b, to, n / _steps);
        along.add(along.last + (p - points.last).distance);
        points.add(p);
      }
      stopsAt.add(along.last);
    }
    return RouteShape._(points, along, stopsAt);
  }

  static const _roundness = .4;
  static const _steps = 48;

  /// Close-set points along the middle of the road.
  final List<Offset> points;
  final List<double> _along;

  /// How far along the road each stop is.
  final List<double> stopsAt;

  double get length => _along.last;

  static Offset _cubic(Offset a, Offset b, Offset c, Offset d, double t) {
    final u = 1 - t;
    return a * (u * u * u) +
        b * (3 * u * u * t) +
        c * (3 * u * t * t) +
        d * (t * t * t);
  }

  /// Turns a count of stops into a distance: 2.5 is halfway from the third stop
  /// to the fourth. A bus can be made to halt [short] of either end of the road,
  /// so that it does not park on top of the school.
  double distanceAt(
    double legs, {
    ({double start, double end}) short = (start: 0, end: 0),
  }) {
    final last = stopsAt.length - 1;
    if (last == 0) return 0;
    double halt(int i) => i == 0
        ? short.start
        : i == last
        ? length - short.end
        : stopsAt[i];
    final i = legs.floor().clamp(0, last - 1);
    return halt(i) + (halt(i + 1) - halt(i)) * (legs - i).clamp(0, 1);
  }

  int _segment(double distance) {
    var low = 0, high = points.length - 2;
    while (low < high) {
      final mid = (low + high + 1) ~/ 2;
      _along[mid] <= distance ? low = mid : high = mid - 1;
    }
    return low;
  }

  /// The point [distance] along the road. Carries on in a straight line past
  /// either end.
  Offset at(double distance) {
    if (points.length < 2) return points.first;
    final i = _segment(distance);
    final step = _along[i + 1] - _along[i];
    if (step == 0) return points[i];
    return points[i] +
        (points[i + 1] - points[i]) * ((distance - _along[i]) / step);
  }

  /// Which way a vehicle of this [wheelbase] faces. Both axles stay on the road,
  /// so it swings through a corner the way a real one does.
  double headingAt(double distance, {double wheelbase = 50}) {
    final d = at(distance + wheelbase / 2) - at(distance - wheelbase / 2);
    return d == Offset.zero ? 0 : d.direction;
  }

  /// The road between two distances, as points to draw a line through.
  List<Offset> stretch(double from, double to) {
    final a = from.clamp(0.0, length), b = to.clamp(0.0, length);
    if (b <= a) return const [];
    return [
      at(a),
      for (var i = 0; i < points.length; i++)
        if (_along[i] > a && _along[i] < b) points[i],
      at(b),
    ];
  }

  /// How close the middle of the road comes to [place].
  double gapTo(Offset place) {
    var best = double.infinity;
    for (var i = 0; i < points.length - 1; i++) {
      best = math.min(best, _gap(place, points[i], points[i + 1]));
    }
    return best;
  }

  static double _gap(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final n = ab.distanceSquared;
    if (n == 0) return (p - a).distance;
    final ap = p - a;
    final t = ((ap.dx * ab.dx + ap.dy * ab.dy) / n).clamp(0.0, 1.0);
    return (p - (a + ab * t)).distance;
  }

  /// The smallest box around the road.
  late final Rect bounds = points.fold(
    Rect.fromCircle(center: points.first, radius: 0),
    (box, p) => box.expandToInclude(Rect.fromCircle(center: p, radius: 0)),
  );
}

/// A line through [points], for drawing.
Path lineThrough(List<Offset> points) {
  final path = Path();
  for (final (i, p) in points.indexed) {
    i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
  }
  return path;
}

/// A smooth closed shape through [corners], for lakes and parks.
Path blobThrough(List<Offset> corners) {
  final n = corners.length;
  final path = Path()..moveTo(corners.first.dx, corners.first.dy);
  for (var i = 0; i < n; i++) {
    final p0 = corners[(i - 1 + n) % n], p1 = corners[i];
    final p2 = corners[(i + 1) % n], p3 = corners[(i + 2) % n];
    final a = p1 + (p2 - p0) / 6, b = p2 - (p3 - p1) / 6;
    path.cubicTo(a.dx, a.dy, b.dx, b.dy, p2.dx, p2.dy);
  }
  return path..close();
}
