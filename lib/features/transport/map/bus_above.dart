import 'dart:math' as math;
import 'dart:ui';

import '../../../core/core.dart';

/// Glass, rubber and lamps look the same on every bus, day or night.
const busGlass = Color(0xFF27313F);
const busRubber = Color(0xFF1B2028);
const busLamp = Color(0xFFFFF7DE);
const busTailLamp = Color(0xFFD8453B);

/// A bus that is not out on a run is plain. Only a live one wears the sun.
const busParked = Color(0xFFF1F3F7);

/// The bus as seen from above, facing right before it is turned.
void paintBusAbove(
  Canvas canvas,
  Palette p, {
  required Offset at,
  required double heading,
  required double length,
  required bool live,

  /// Above 0 it swells for a moment, as when somebody climbs on.
  double swell = 0,
}) {
  final l = length, w = length * .43;
  final body = live ? p.sun : busParked;
  final roof = Color.lerp(body, const Color(0xFFFFFFFF), live ? .36 : .8)!;
  final edge = Color.lerp(body, busRubber, live ? .42 : .5)!;
  final trim = Color.lerp(body, busRubber, live ? .16 : .2)!;
  final paint = Paint();

  // x runs from the back bumper (-.5) to the front (.5), y from side to side.
  void box(double x1, double y1, double x2, double y2, double r, Color color) {
    canvas.drawRRect(
      RRect.fromLTRBR(x1 * l, y1 * w, x2 * l, y2 * w, Radius.circular(r * w)),
      paint..color = color,
    );
  }

  canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..rotate(heading)
    ..scale(1 + swell * .08, 1 + swell * .22);

  // A rim in the page's colour keeps it clear of whatever it drives over.
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: l + 4, height: w + 4),
      Radius.circular(w * .25 + 2),
    ),
    paint..color = p.canvas,
  );
  // Mirrors stick out like ears, so the front is plain to see.
  for (final side in const [-1, 1]) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(.375 * l, side * .56 * w),
          width: math.max(2.2, .055 * l),
          height: math.max(3.4, .22 * w),
        ),
        Radius.circular(w * .06),
      ),
      paint..color = edge,
    );
  }
  final line = math.max(.9, l * .018);
  box(-.5, -.5, .5, .5, .25, edge);
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset.zero,
        width: l - line * 2,
        height: w - line * 2,
      ),
      Radius.circular(w * .25 - line),
    ),
    paint..color = body,
  );
  // Side windows, seen edge on, then the roof over them.
  box(-.4, -.41, .27, .41, .1, busGlass);
  box(-.42, -.3, .29, .3, .12, roof);
  box(-.3, -.15, -.14, .15, .07, trim);
  box(.0, -.15, .16, .15, .07, trim);
  canvas.drawPath(
    Path()
      ..moveTo(.335 * l, -.37 * w)
      ..quadraticBezierTo(.37 * l, 0, .335 * l, .37 * w)
      ..lineTo(.42 * l, .31 * w)
      ..quadraticBezierTo(.465 * l, 0, .42 * l, -.31 * w)
      ..close(),
    paint..color = busGlass,
  );
  for (final side in const [-1, 1]) {
    box(.455, side * .33 - .09, .487, side * .33 + .09, .05, busLamp);
    box(-.487, side * .33 - .09, -.462, side * .33 + .09, .05, busTailLamp);
  }
  canvas.restore();
}
