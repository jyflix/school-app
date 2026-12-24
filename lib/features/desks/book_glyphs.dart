import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../data/data.dart';
import 'print_tools.dart';

/// Paints a genre's small mark, one unit across and centred on the origin, for
/// the foot of a spine.
void paintGlyph(Canvas c, Genre genre, Color ink) {
  final fill = inkFill(ink);
  switch (genre) {
    case Genre.adventure:
      c
        ..drawPath(polygon([(.05, -.5), (.05, .22), (.48, .22)]), fill)
        ..drawPath(polygon([(-.05, -.26), (-.05, .22), (-.4, .22)]), fill)
        ..drawPath(polygon([(-.48, .3), (.5, .3), (.3, .5), (-.3, .5)]), fill);
    case Genre.classic:
      c.drawPath(
        Path.combine(
          PathOperation.difference,
          arch(-.36, -.5, .36, .5),
          arch(-.17, -.26, .17, .5),
        ),
        fill,
      );
    case Genre.fantasy:
      drawCrescent(c, Offset.zero, .5, ink);
    case Genre.mystery:
      c
        ..drawCircle(const Offset(-.1, -.1), .3, inkLine(ink, .16))
        ..drawLine(
          const Offset(.16, .16),
          const Offset(.42, .42),
          inkLine(ink, .18),
        );
    case Genre.science:
      c
        ..drawCircle(Offset.zero, .24, fill)
        ..save()
        ..rotate(-.6)
        ..drawOval(
          Rect.fromCenter(center: Offset.zero, width: 1.05, height: .42),
          inkLine(ink, .1),
        )
        ..restore();
    case Genre.history:
      c
        ..drawPath(polygon([(-.5, -.18), (0, -.5), (.5, -.18)]), fill)
        ..drawRect(const Rect.fromLTRB(-.5, .34, .5, .5), fill);
      for (final x in const [-.4, -.08, .24]) {
        c.drawRect(Rect.fromLTWH(x, -.1, .16, .38), fill);
      }
    case Genre.poetry:
      drawLeaf(c, const Offset(-.42, .42), -math.pi / 4, 1.2, ink);
    case Genre.biography:
      c
        ..drawCircle(const Offset(0, -.24), .25, fill)
        ..drawPath(
          Path()
            ..moveTo(-.44, .5)
            ..quadraticBezierTo(-.4, .06, 0, .06)
            ..quadraticBezierTo(.4, .06, .44, .5)
            ..close(),
          fill,
        );
  }
}
