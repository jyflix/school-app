import 'package:flutter/rendering.dart' show BoxParentData;
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../map/bus_above.dart';
import '../map/bus_tracker.dart';
import '../map/map_ink.dart';
import '../map/buses_painter.dart' show paintSchool;

/// A route as a straight road down the page, with a stop on every row and the
/// bus driving down it.
class StopLine extends StatefulWidget {
  const StopLine({
    super.key,
    required this.trip,
    required this.stops,
    required this.motion,
    required this.row,
    this.mine,
  });

  final Trip trip;

  /// In the order this trip visits them.
  final List<BusStop> stops;
  final BusMotion motion;

  /// Builds what stands beside each stop.
  final Widget Function(BuildContext context, BusStop stop, int index) row;

  /// The stop to mark as the reader's own.
  final String? mine;

  /// The width kept clear for the road.
  static const gutter = 50.0;

  @override
  State<StopLine> createState() => _StopLineState();
}

class _StopLineState extends State<StopLine> {
  late var _keys = _freshKeys();

  List<GlobalKey> _freshKeys() => [for (final _ in widget.stops) GlobalKey()];

  @override
  void didUpdateWidget(StopLine old) {
    super.didUpdateWidget(old);
    if (old.stops.length != widget.stops.length) _keys = _freshKeys();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _RoadPainter(this, context.colors),
    foregroundPainter: _BusPainter(this, context.colors),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, stop) in widget.stops.indexed)
          ConstrainedBox(
            key: _keys[i],
            constraints: const BoxConstraints(minHeight: 62),
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: StopLine.gutter),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                heightFactor: 1,
                child: widget.row(context, stop, i),
              ),
            ),
          ),
      ],
    ),
  );

  /// Where the middle of each row came out, once the rows have been laid out.
  List<double> get _centres => [
    for (final k in _keys)
      if (k.currentContext?.findRenderObject() case final RenderBox box)
        (box.parentData! as BoxParentData).offset.dy + box.size.height / 2,
  ];
}

const _x = 18.0;

/// How far down the page a trip has come.
double _along(List<double> centres, double stops) {
  final last = centres.length - 1;
  final i = stops.floor().clamp(0, last);
  if (i == last) return centres[last];
  return centres[i] + (centres[i + 1] - centres[i]) * (stops - i).clamp(0, 1);
}

class _RoadPainter extends CustomPainter {
  _RoadPainter(this.line, this.palette) : super(repaint: line.widget.motion);

  final _StopLineState line;
  final Palette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final centres = line._centres;
    if (centres.length < 2) return;
    final p = palette;
    final ink = MapInk.of(p);
    final trip = line.widget.trip;
    final live = trip.state == TripState.running;
    final road = Paint()
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round
      ..color = ink.road;
    final top = Offset(_x, centres.first), end = Offset(_x, centres.last);
    canvas.drawLine(top, end, road);
    for (var y = top.dy + 9; y < end.dy - 6; y += 13) {
      canvas.drawLine(
        Offset(_x, y),
        Offset(_x, y + 6),
        Paint()
          ..strokeWidth = 1.5
          ..color = ink.line,
      );
    }
    final here = _along(centres, line.widget.motion.stops);
    if (trip.state != TripState.waiting) {
      canvas.drawLine(top, Offset(_x, here), road..color = p.accent);
    }
    final morning = trip.run == TripRun.morning;
    for (final (i, y) in centres.indexed) {
      final at = Offset(_x, y);
      if (i == (morning ? centres.length - 1 : 0)) {
        paintSchool(canvas, p, at, 26);
        continue;
      }
      final passed = trip.state != TripState.waiting && y <= here + 1;
      final mine = line.widget.stops[i].id == line.widget.mine;
      final next = live && i == trip.stopIndex;
      final r = mine || next ? 9.5 : 7.5;
      final fill = Paint();
      canvas
        ..drawCircle(at, r + 2.2, fill..color = p.canvas)
        ..drawCircle(
          at,
          r,
          fill..color = passed || mine || next ? p.accent : p.inkFaint,
        )
        ..drawCircle(at, r * .5, fill..color = p.canvas);
    }
  }

  @override
  bool shouldRepaint(_RoadPainter old) => true;
}

class _BusPainter extends CustomPainter {
  _BusPainter(this.line, this.palette) : super(repaint: line.widget.motion);

  final _StopLineState line;
  final Palette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final centres = line._centres;
    if (centres.length < 2) return;
    final trip = line.widget.trip;
    final live = trip.state == TripState.running;
    var y = _along(centres, line.widget.motion.stops);
    // Beside the school's mark, not on top of it.
    if (trip.run == TripRun.morning) {
      y = y.clamp(centres.first, centres.last - 34);
    } else {
      y = y.clamp(centres.first + 34, centres.last);
    }
    paintBusAbove(
      canvas,
      palette,
      at: Offset(_x, y),
      heading: 1.5708,
      length: 36,
      live: live,
    );
  }

  @override
  bool shouldRepaint(_BusPainter old) => true;
}
