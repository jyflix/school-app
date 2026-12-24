import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'road_shape.dart';

/// The syllabus road pulled straight, for a line in a list: one stop per unit,
/// filled as far as the class has got, with the sun there.
class RoadStrip extends StatelessWidget {
  const RoadStrip(this.units, {super.key, this.height = 16});

  final List<SyllabusUnit> units;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final place = placeIn(units);
    final at = units.isEmpty
        ? 0.0
        : (place.unit +
                  (place.unit < units.length
                      ? place.done / units[place.unit].topics.length
                      : 0)) /
              units.length;
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: at),
        duration: context.motion(const Duration(milliseconds: 1000)),
        curve: Motion.enter,
        builder: (context, v, _) => CustomPaint(
          size: Size(double.infinity, height),
          painter: _StripPainter(at: v, stops: units.length, colors: p),
        ),
      ),
    );
  }
}

class _StripPainter extends CustomPainter {
  const _StripPainter({
    required this.at,
    required this.stops,
    required this.colors,
  });

  final double at;
  final int stops;
  final Palette colors;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.height / 2;
    final y = r;
    // The ends of the road line up with the words above it. Only the sun, which
    // is wider, has to keep off the edge.
    final from = size.height * .2;
    final length = size.width - from * 2;
    final head = (from + length * at).clamp(r, size.width - r);
    final pen = Paint()
      ..strokeWidth = from * 2
      ..strokeCap = StrokeCap.round
      ..color = colors.tint(colors.accent, .18);
    canvas
      ..drawLine(Offset(from, y), Offset(from + length, y), pen)
      ..drawLine(Offset(from, y), Offset(head, y), pen..color = colors.accent);
    for (var i = 1; i < stops; i++) {
      final x = from + length * i / stops;
      canvas.drawCircle(
        Offset(x, y),
        size.height * .13,
        Paint()
          ..color = x < head
              ? colors.onAccent.withValues(alpha: .85)
              : colors.canvas,
      );
    }
    canvas
      ..drawCircle(Offset(head, y), r, Paint()..color = colors.canvas)
      ..drawCircle(Offset(head, y), r * .74, Paint()..color = colors.sun);
  }

  @override
  bool shouldRepaint(_StripPainter old) =>
      old.at != at || old.stops != stops || old.colors != colors;
}
