import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'book_look.dart';

/// The inks a cover is printed in.
@immutable
class CoverInks {
  const CoverInks({
    required this.cloth,
    required this.shade,
    required this.mist,
    required this.foil,
    required this.pop,
  });

  CoverInks.of(BookLook look)
    : this(
        cloth: look.cloth,
        shade: look.shade,
        mist: look.mist,
        foil: look.foil,
        pop: look.pop,
      );

  /// An unprinted paper jacket.
  static const paper = CoverInks(
    cloth: Color(0xFFF1E8D4),
    shade: Color(0xFFD9CBAE),
    mist: Color(0xFFE2D6BC),
    foil: Color(0xFFC3B08A),
    pop: Color(0xFFB79C6B),
  );

  final Color cloth;
  final Color shade;
  final Color mist;
  final Color foil;
  final Color pop;
}

/// A flat colour.
Paint inkFill(Color c) => Paint()..color = c;

/// A line with round ends.
Paint inkLine(Color c, double width) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

/// A shape with straight sides.
Path polygon(List<(double, double)> points) =>
    Path()..addPolygon([for (final (x, y) in points) Offset(x, y)], true);

/// A doorway with a round top.
Path arch(double left, double top, double right, double bottom) =>
    Path()..addRRect(
      RRect.fromLTRBAndCorners(
        left,
        top,
        right,
        bottom,
        topLeft: Radius.circular((right - left) / 2),
        topRight: Radius.circular((right - left) / 2),
      ),
    );

/// A star with four points.
void drawStar(Canvas c, Offset at, double r, Color color) {
  final path = Path();
  for (var k = 0; k < 8; k++) {
    final reach = k.isEven ? r : r * .34;
    final a = k * math.pi / 4;
    final p = at + Offset(math.sin(a), -math.cos(a)) * reach;
    k == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
  }
  c.drawPath(path..close(), inkFill(color));
}

/// A new moon.
void drawCrescent(Canvas c, Offset at, double r, Color color) => c.drawPath(
  Path.combine(
    PathOperation.difference,
    Path()..addOval(Rect.fromCircle(center: at, radius: r)),
    Path()..addOval(
      Rect.fromCircle(center: at + Offset(r * .5, -r * .24), radius: r * .84),
    ),
  ),
  inkFill(color),
);

/// A leaf growing from [at].
void drawLeaf(Canvas c, Offset at, double angle, double size, Color color) {
  c
    ..save()
    ..translate(at.dx, at.dy)
    ..rotate(angle)
    ..drawPath(
      Path()
        ..quadraticBezierTo(size * .5, -size * .42, size, 0)
        ..quadraticBezierTo(size * .5, size * .42, 0, 0),
      inkFill(color),
    )
    ..restore();
}
