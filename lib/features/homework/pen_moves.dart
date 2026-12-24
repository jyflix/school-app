import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';

import '../../data/data.dart';

/// The colours of a red pen: its ink and barrel, the cone, and the tip.
typedef PenLook = ({Color ink, Color cone, Color tip});

/// One thing a hand does with a pen, and how long it takes.
sealed class PenMove {
  const PenMove(this.ms);

  final double ms;

  /// Where the tip is, a [share] of the way through. Null while it is away.
  Offset? tip(double share);

  void paint(Canvas canvas, double share, PenLook look);
}

/// Waits, with the pen away.
class PenRest extends PenMove {
  const PenRest(super.ms);

  @override
  Offset? tip(double share) => null;

  @override
  void paint(Canvas canvas, double share, PenLook look) {}
}

/// Carries the pen through the air to where it is needed next.
class PenLift extends PenMove {
  PenLift(this.from, this.to, {double? ms})
    : super(ms ?? 110 + (to - from).distance * 1.05);

  final Offset from;
  final Offset to;

  @override
  Offset tip(double share) {
    final t = Curves.easeInOut.transform(share);
    final high = math.min(26.0, (to - from).distance * .16);
    return Offset.lerp(from, to, t)! -
        Offset(-3, high * math.sin(share * math.pi));
  }

  @override
  void paint(Canvas canvas, double share, PenLook look) {}
}

/// Draws a line: a tick, a ring, an underline.
class PenLine extends PenMove {
  PenLine(this.path, this.width, {double? ms})
    : metric = path.computeMetrics().firstOrNull,
      super(ms ?? 120 + (path.computeMetrics().firstOrNull?.length ?? 0) * 1.8);

  final Path path;
  final double width;
  final PathMetric? metric;

  double _along(double share) =>
      (metric?.length ?? 0) * Curves.easeInOutSine.transform(share);

  @override
  Offset? tip(double share) =>
      metric?.getTangentForOffset(_along(share))?.position;

  @override
  void paint(Canvas canvas, double share, PenLook look) {
    if (share <= 0) return;
    final ink = Paint()
      ..color = look.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      share >= 1 ? path : metric?.extractPath(0, _along(share)) ?? path,
      ink,
    );
  }
}

/// Writes one line of words from left to right.
class PenWords extends PenMove {
  PenWords(this.words, this.at, this.line, {required double ms}) : super(ms);

  final TextPainter words;

  /// The corner of all the words, and the part that belongs to this line.
  final Offset at;
  final Rect line;

  double _x(double share) => line.left + (line.width + 4) * share;

  @override
  Offset tip(double share) => Offset(
    _x(share),
    line.top + line.height * (.62 + .16 * math.sin(share * line.width * .34)),
  );

  @override
  void paint(Canvas canvas, double share, PenLook look) {
    if (share <= 0) return;
    canvas
      ..save()
      ..clipRect(
        Rect.fromLTRB(line.left - 6, line.top, _x(share), line.bottom),
      );
    words.paint(canvas, at);
    canvas.restore();
  }
}

/// Pen strokes as smooth lines. Points are shares of [width].
Path strokePath(PenStroke stroke, double width, [Offset at = Offset.zero]) {
  final points = stroke.points;
  Offset point(int i) =>
      at + Offset(points[i * 2] * width, points[i * 2 + 1] * width);
  final n = points.length ~/ 2;
  final path = Path()..moveTo(point(0).dx, point(0).dy);
  if (n < 3) {
    final end = point(n - 1);
    // Never quite zero long, so that a dot shows.
    return path..lineTo(end.dx + .01, end.dy);
  }
  for (var i = 1; i < n - 1; i++) {
    final a = point(i);
    final middle = (a + point(i + 1)) / 2;
    path.quadraticBezierTo(a.dx, a.dy, middle.dx, middle.dy);
  }
  final end = point(n - 1);
  return path..lineTo(end.dx, end.dy);
}

/// How far outside a score its ring runs. Digits in the pen's hand stand
/// taller than their line.
const ringRoom = EdgeInsets.fromLTRB(20, 13, 20, 6);

/// A ring drawn round something by hand: not quite closed, not quite even.
Path ringPath(Rect around) {
  final path = Path();
  const steps = 40;
  for (var i = 0; i <= steps; i++) {
    final angle = -2.3 + i / steps * 6.9;
    final grow = .97 + i * .0022;
    final x = around.center.dx + around.width / 2 * grow * math.cos(angle);
    final y =
        around.center.dy +
        around.height / 2 * grow * math.sin(angle) +
        math.cos(angle) * -2;
    i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
  }
  return path;
}

/// A tick with its foot where the page was touched.
PenStroke tickAt(double x, double y) => PenStroke([
  for (final (dx, dy) in const [
    (-.028, -.022),
    (-.012, -.004),
    (0.0, .012),
    (.014, -.022),
    (.036, -.062),
    (.06, -.098),
  ]) ...[(x + dx).clamp(0.0, 1.0), math.max(0.0, y + dy)],
]);

/// A red pen, held the way a right hand holds one. The tip is at [at].
void paintPen(
  Canvas canvas,
  Offset at,
  PenLook look, {
  double size = 1,
  double opacity = 1,
  double angle = .62,
}) {
  Paint fill(Color c) => Paint()..color = c.withValues(alpha: opacity);
  Path shape(List<Offset> points) => Path()..addPolygon(points, true);
  final dark = Color.lerp(look.ink, const Color(0xFF14171F), .28)!;
  canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..rotate(angle)
    ..scale(size)
    ..drawPath(
      shape(const [Offset(-6, -27), Offset(6, -27), Offset(0, 0)]),
      fill(look.cone),
    )
    ..drawPath(
      shape(const [Offset(-2.2, -10), Offset(2.2, -10), Offset(0, 0)]),
      fill(look.tip),
    )
    ..drawRRect(
      RRect.fromRectAndCorners(
        const Rect.fromLTRB(-6, -118, 6, -27),
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      ),
      fill(look.ink),
    )
    ..drawRect(const Rect.fromLTRB(1.5, -118, 6, -27), fill(dark))
    ..drawRect(const Rect.fromLTRB(-6, -44, 6, -39), fill(look.cone))
    ..restore();
}
