import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import 'bus_above.dart';
import 'bus_tracker.dart';
import 'map_ink.dart';
import 'route_shape.dart';

/// One bus as the map draws it.
class DrawnBus {
  const DrawnBus({
    required this.shape,
    required this.motion,
    required this.live,
    required this.moving,
    this.color,
    this.next,
    this.homeward = false,
    this.schoolGap = 0,
  });

  /// The road in the order this run drives it.
  final RouteShape shape;
  final BusMotion motion;

  /// Out on a run, so it wears the sun.
  final bool live;
  final bool moving;

  /// The driven stretch. Defaults to the accent.
  final Color? color;

  /// The stop it is at or heading for, drawn larger.
  final int? next;

  /// Driving away from the school rather than towards it.
  final bool homeward;

  /// How far from the school's mark the bus halts, in town units.
  final double schoolGap;

  int get _school => homeward ? 0 : shape.stopsAt.length - 1;

  double get distance => shape.distanceAt(
    motion.stops,
    short: homeward ? (start: schoolGap, end: 0) : (start: 0, end: schoolGap),
  );
}

/// Paints what moves on the map: the road already driven, the stops as they are
/// passed, and the buses. Repaints when a bus moves, and only then.
class BusesPainter extends CustomPainter {
  BusesPainter({
    required this.buses,
    required this.zoom,
    required this.palette,
    required this.school,
    required this.bob,
    this.smallStops = false,
  }) : super(repaint: Listenable.merge([bob, for (final b in buses) b.motion]));

  final List<DrawnBus> buses;
  final MapZoom zoom;
  final Palette palette;

  /// Where the school stands, in the town.
  final Offset school;

  /// Runs once each time somebody climbs on.
  final Animation<double> bob;
  final bool smallStops;

  @override
  void paint(Canvas canvas, Size size) {
    for (final b in buses) {
      _driven(canvas, b);
    }
    for (final b in buses) {
      _stops(canvas, b);
    }
    paintSchool(canvas, palette, zoom.place(school), zoom.school);
    for (final b in buses) {
      _bus(canvas, b);
    }
  }

  void _driven(Canvas canvas, DrawnBus b) {
    final way = b.shape.stretch(0, b.distance);
    if (way.length < 2) return;
    canvas.drawPath(
      lineThrough([for (final p in way) zoom.place(p)]),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = zoom.road
        ..color = b.color ?? palette.accent,
    );
  }

  void _stops(Canvas canvas, DrawnBus b) {
    final p = palette;
    final colour = b.color ?? p.accent;
    final done = b.distance;
    final r = smallStops ? zoom.road * .34 : zoom.stop;
    final paint = Paint();
    for (final (i, at) in b.shape.stopsAt.indexed) {
      if (i == b._school) continue;
      final center = zoom.place(b.shape.at(at));
      if (smallStops) {
        canvas.drawCircle(center, r, paint..color = p.canvas);
        continue;
      }
      // Each stop swells a little as the bus rolls over it.
      final near = (done - at) / 46;
      final swell = b.live ? math.exp(-near * near) * .22 : 0.0;
      final big = i == b.next ? 1.28 : 1.0;
      final radius = r * (big + swell);
      final passed = b.live
          ? done >= at - 1
          : done > at || (done == at && done > 0);
      canvas
        ..drawCircle(center, radius + 2.4, paint..color = p.canvas)
        ..drawCircle(
          center,
          radius,
          paint..color = passed || i == b.next ? colour : p.inkFaint,
        )
        ..drawCircle(center, radius * .52, paint..color = p.canvas);
    }
  }

  void _bus(Canvas canvas, DrawnBus b) {
    final length = zoom.bus;
    final at = zoom.place(b.shape.at(b.distance));
    if (b.moving) {
      final t = Curves.easeOut.transform(b.motion.beat);
      canvas.drawCircle(
        at,
        length * (.5 + t * .42),
        Paint()..color = palette.sun.withValues(alpha: (1 - t) * .5),
      );
    }
    paintBusAbove(
      canvas,
      palette,
      at: at,
      heading: b.shape.headingAt(
        b.distance,
        wheelbase: length * .56 / zoom.scale,
      ),
      length: length,
      live: b.live,
      swell: math.sin(bob.value * math.pi * 3) * (1 - bob.value),
    );
  }

  @override
  bool shouldRepaint(BusesPainter old) => true;
}

/// The school's own mark: the fin of the sundial on its hill.
void paintSchool(Canvas canvas, Palette p, Offset at, double size) {
  final box = Rect.fromCenter(center: at, width: size, height: size);
  final corner = Radius.circular(size * .32);
  final paint = Paint();
  canvas
    ..drawRRect(
      RRect.fromRectAndRadius(
        box.inflate(2.6),
        corner + const Radius.circular(2),
      ),
      paint..color = p.canvas,
    )
    ..save()
    ..clipRRect(RRect.fromRectAndRadius(box, corner))
    ..drawRect(box, paint..color = p.hill)
    ..translate(box.left, box.top)
    ..scale(size)
    ..drawPath(
      // The fin's shadow falls across the hill.
      Path()
        ..moveTo(.3, .72)
        ..lineTo(.7, .72)
        ..lineTo(1.06, 1.04)
        ..lineTo(.72, 1.04)
        ..close(),
      paint..color = p.hillShade,
    )
    ..drawPath(
      Path()
        ..moveTo(.26, .74)
        ..lineTo(.72, .74)
        ..lineTo(.72, .22)
        ..close(),
      paint..color = const Color(0xFFFFFFFF),
    )
    ..restore();
}
