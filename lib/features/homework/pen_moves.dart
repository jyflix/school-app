import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';

import '../../data/data.dart';

/// The colours of a red pen: its ink, which the barrel shares, and the cone.
typedef PenLook = ({Color ink, Color cone});

/// One thing a hand does with a pen, and how long that takes when it is not
/// in a hurry.
sealed class PenMove {
  const PenMove(this.ms);

  final double ms;

  /// Where the tip is, a [share] of the way through. Null while it is away.
  Offset? tip(double share);

  /// Where this leaves ink, if it does.
  Rect? get area => null;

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

  @override
  late final Rect area = path.getBounds();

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

  @override
  Rect get area => line;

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
  return _joined([
    for (var i = 0; i + 1 < points.length; i += 2)
      at + Offset(points[i] * width, points[i + 1] * width),
  ]);
}

/// A ring drawn round something by hand: not quite closed, not quite even.
Path ringPath(Rect around) {
  const steps = 26;
  Offset at(double share) {
    final angle = -2.35 + share * 6.95;
    final grow = .92 + share * .12;
    return around.center +
        Offset(
          around.width / 2 * grow * math.cos(angle),
          around.height / 2 * grow * math.sin(angle) - 2 * math.cos(angle),
        );
  }

  return _joined([for (var i = 0; i <= steps; i++) at(i / steps)]);
}

/// A small star beside a [ring], in one go from the lower left and back again.
/// It is large enough for its middle to stay open under a pen this [thick].
Path starPath(Rect ring, double thick) {
  // A little off from where a ruler would put the corners.
  const corners = [
    Offset(-.62, .86),
    Offset(.05, -1),
    Offset(.62, .78),
    Offset(-1, -.24),
    Offset(1, -.32),
    Offset(-.74, .8),
  ];
  final size = math.max(14.0, thick * 4.6);
  final center = ring.centerRight + Offset(size + 9, -size * .5);
  return Path()
    ..addPolygon([for (final c in corners) center + c * size], false);
}

/// Goes through the middle of each pair of points, the way a hand would.
Path _joined(List<Offset> points) {
  final path = Path()..moveTo(points.first.dx, points.first.dy);
  for (var i = 1; i < points.length - 1; i++) {
    final a = points[i];
    final middle = (a + points[i + 1]) / 2;
    path.quadraticBezierTo(a.dx, a.dy, middle.dx, middle.dy);
  }
  // Never quite zero long, so that a dot shows.
  return path..lineTo(points.last.dx + .01, points.last.dy);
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
      fill(look.ink),
    )
    ..drawRRect(
      RRect.fromRectAndCorners(
        const Rect.fromLTRB(-6, -118, 6, -27),
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      ),
      fill(look.ink),
    )
    ..drawRRect(
      RRect.fromRectAndCorners(
        const Rect.fromLTRB(1.5, -118, 6, -27),
        topRight: const Radius.circular(4),
      ),
      fill(dark),
    )
    ..drawRect(const Rect.fromLTRB(-6, -44, 6, -39), fill(look.cone))
    ..restore();
}
