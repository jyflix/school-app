import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../map/bus_above.dart';
import '../map/bus_tracker.dart';
import '../map/map_ink.dart';

/// A route as one straight road across the page, with its bus on it. The school
/// is at the end the bus is driving to in the morning, and from in the
/// afternoon.
class RouteStrip extends StatelessWidget {
  const RouteStrip({
    super.key,
    required this.trip,
    required this.stops,
    required this.motion,
    required this.color,
  });

  final Trip trip;
  final int stops;
  final BusMotion motion;
  final Color color;

  static const height = 38.0;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _StripPainter(trip, stops, motion, color, context.colors),
      ),
    ),
  );
}

class _StripPainter extends CustomPainter {
  _StripPainter(this.trip, this.stops, this.motion, this.color, this.p)
    : super(repaint: motion);

  final Trip trip;
  final int stops;
  final BusMotion motion;
  final Color color;
  final Palette p;

  static const _bus = 38.0;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    const left = _bus / 2;
    final right = size.width - _bus / 2;
    double x(double stop) => left + (right - left) * stop / (stops - 1);

    final road = Paint()
      ..strokeWidth = 11
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(left, y),
      Offset(right, y),
      road..color = Color.lerp(MapInk.of(p).land, color, p.isDark ? .4 : .32)!,
    );
    final here = x(motion.stops);
    if (trip.state != TripState.waiting) {
      canvas.drawLine(Offset(left, y), Offset(here, y), road..color = color);
    }
    final school = trip.run == TripRun.morning ? stops - 1 : 0;
    final paint = Paint();
    for (var i = 0; i < stops; i++) {
      final at = Offset(x(i.toDouble()), y);
      if (i == school) {
        // The school's mark is square, as it is on the map.
        final box = Rect.fromCenter(center: at, width: 21, height: 21);
        canvas
          ..drawRRect(
            RRect.fromRectAndRadius(
              box.inflate(2.5),
              const Radius.circular(8.5),
            ),
            paint..color = p.canvas,
          )
          ..drawRRect(
            RRect.fromRectAndRadius(box, const Radius.circular(6)),
            paint..color = p.ink,
          )
          ..drawPath(
            Path()
              ..moveTo(at.dx - 4.5, at.dy + 4.5)
              ..lineTo(at.dx + 4.5, at.dy + 4.5)
              ..lineTo(at.dx + 4.5, at.dy - 5)
              ..close(),
            paint..color = p.canvas,
          );
      } else {
        canvas.drawCircle(at, 3.4, paint..color = p.canvas);
      }
    }
    // Beside the school rather than on top of it.
    final gap = _bus / 2 + 16;
    final bus = school == 0
        ? here.clamp(x(0) + gap, right)
        : here.clamp(left, x(stops - 1) - gap);
    paintBusAbove(
      canvas,
      p,
      at: Offset(bus.toDouble(), y),
      heading: 0,
      length: _bus,
      live: trip.state == TripState.running,
    );
  }

  @override
  bool shouldRepaint(_StripPainter old) =>
      old.trip != trip || old.color != color || old.p != p;
}
