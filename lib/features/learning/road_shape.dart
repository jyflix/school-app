import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/rendering.dart';

import '../../data/data.dart';

/// Where a class is in a course: the unit it is on, and how many of that unit's
/// topics have been taught. A unit past the last one means the course is done.
typedef Place = ({int unit, int done});

/// The first unit that is not finished.
Place placeIn(List<SyllabusUnit> units) {
  final unit = units.indexWhere((u) => u.status != UnitStatus.done);
  return unit < 0
      ? (unit: units.length, done: 0)
      : (unit: unit, done: units[unit].doneTopics);
}

/// The size and position of one unit on the page, as it was laid out.
typedef LaidStop = ({
  /// The middle of the round marker.
  Offset at,

  /// The bottom of everything that belongs to the stop.
  double bottom,

  /// The middle of each topic, top to bottom.
  List<double> topics,
});

/// The course as a road. It runs down beside each unit, then bends across the
/// page to the next one.
///
/// It is built from where the units ended up on the page, so the stops are on
/// the road at every screen width and text size.
class RoadShape {
  RoadShape(this.stops) {
    final path = Path()..moveTo(stops.first.at.dx, 0);
    var length = 0.0;
    for (final (i, stop) in stops.indexed) {
      path.lineTo(stop.at.dx, stop.at.dy);
      length += i == 0 ? stop.at.dy : stop.at.dy - _landing(i).dy;
      _stopAt.add(length);
      if (i == stops.length - 1) break;

      final turn = Offset(stop.at.dx, _runEnd(i));
      path.lineTo(turn.dx, turn.dy);
      length += turn.dy - stop.at.dy;
      _runAt.add(length);

      final end = _landing(i + 1);
      final bend = Path()
        ..moveTo(turn.dx, turn.dy)
        ..cubicTo(
          turn.dx,
          turn.dy + (end.dy - turn.dy) * 1.02,
          end.dx,
          end.dy - (end.dy - turn.dy) * 1.02,
          end.dx,
          end.dy,
        );
      path.extendWithPath(bend, Offset.zero);
      length += bend.computeMetrics().first.length;
    }
    metric = path.computeMetrics().first;
  }

  final List<LaidStop> stops;
  late final PathMetric metric;

  /// How far along the road each stop is.
  final _stopAt = <double>[];

  /// How far along the road leaves each unit and starts to bend.
  final _runAt = <double>[];

  /// The radius of a stop's marker.
  static const marker = 26.0;

  /// The road stops short of a marker by this much when the class has not
  /// started its unit.
  static const _before = 56.0;

  double stopAt(int i) => _stopAt[i];

  /// The road is straight again just above each marker.
  Offset _landing(int i) => stops[i].at.translate(0, -marker);

  double _runEnd(int i) =>
      math.max(stops[i].bottom, stops[i].at.dy + marker + 22);

  /// How far along the road [place] is.
  double lengthAt(Place place) {
    if (place.unit >= stops.length - 1) return _stopAt.last - _before;
    final at = _stopAt[place.unit];
    if (place.done == 0) return math.max(16, at - _before);
    final stop = stops[place.unit];
    // Beside the topic that comes next, or at the bend while the topics are
    // folded away.
    final y = place.done < stop.topics.length
        ? stop.topics[place.done]
        : _runEnd(place.unit);
    return at +
        (y - stop.at.dy).clamp(
          math.min(marker + 20, _runEnd(place.unit) - stop.at.dy),
          _runEnd(place.unit) - stop.at.dy,
        );
  }
}
