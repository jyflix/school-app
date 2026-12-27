import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'figure.dart';

final _waistcoat = Path.combine(
  PathOperation.intersect,
  // A trace higher than the shirt, whose white would shine out along its edge.
  FigurePen.shoulders(half: 34, top: -34.3),
  Path()
    ..moveTo(-12.7, -44)
    ..lineTo(0, -7)
    ..lineTo(12.7, -44)
    ..lineTo(21, -44)
    ..quadraticBezierTo(24, -30, 25, -18)
    ..lineTo(25, 90)
    ..lineTo(-25, 90)
    ..lineTo(-25, -18)
    ..quadraticBezierTo(-24, -30, -21, -44)
    ..close(),
);

final _quiff = Path()
  ..moveTo(-19.8, -61)
  ..cubicTo(-24, -84, -8, -89, 4, -84.5)
  ..cubicTo(18, -85, 22.5, -74, 19.8, -61)
  ..quadraticBezierTo(17, -69, 13, -73)
  ..quadraticBezierTo(-2, -69.5, -9, -75)
  ..quadraticBezierTo(-14, -70, -16, -65)
  ..close();

/// Adds it all up, and out comes the paper.
void drawAccountant(FigurePen pen, Wear wear) {
  const skin = Color(0xFFE3AC80);
  const hair = Color(0xFF9A4A28);
  const waistcoat = Color(0xFF34A1AE);
  final canvas = pen.canvas;
  final pose = pen.pose;
  canvas
    ..save()
    ..translate(-3 * pen.raise, 0);
  pen
    ..body(FigurePen.paper, half: 34)
    ..shape(_waistcoat, waistcoat)
    ..collar(tie: wear.deep, depth: -7)
    ..neck(skin, to: -32)
    ..head(skin)
    // Without stubble he would be a pupil.
    ..beard(const Color(0xFFC2805A))
    ..shape(_quiff, hair)
    ..face(skin, lips: const Color(0xFF572F24), blushing: 0);
  if (!pen.portrait) {
    // One last key.
    final press = pose.hop(0, .3);
    pen.arm(
      const Offset(-27, 9),
      Offset(8 + 5 * press, -11 - 3 * press),
      elbow: const Offset(-27, 9),
      sleeve: FigurePen.paper,
      folded: .5,
      skin: skin,
    );
    final out = 32 * pen.raise + 5 * pose.hop(0, .6);
    final at = Offset(20.5 + 6 * pen.raise, -21);
    final tilt = .16 * pen.raise;
    // The other hand holds it by its edge, and the arm goes behind it.
    pen.arm(
      const Offset(32, 17),
      at +
          Offset(
            13 * math.cos(tilt) - 8 * math.sin(tilt),
            13 * math.sin(tilt) + 8 * math.cos(tilt),
          ),
      elbow: const Offset(32, 17),
      sleeve: FigurePen.paper,
      folded: .5,
      skin: skin,
      width: 11,
    );
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(tilt);
    if (out > .5) {
      pen.box(-7, -16 - out, 7, -10, Colors.white, 1);
      for (var row = 0; row * 7 < out - 7; row++) {
        final y = -9.0 - out + row * 7;
        canvas.drawLine(
          Offset(-3.6, y),
          Offset(row.isEven ? 3.6 : .6, y),
          pen.line(const Color(0xFF9AA5B5), 1.8),
        );
      }
    }
    pen
      ..box(-12.5, -17.5, 12.5, 16.5, FigurePen.iron, 4.5)
      ..box(-9, -14, 9, -7, const Color(0xFFCFE9E4), 2);
    for (var i = 0; i < 9; i++) {
      pen.circle(
        -6.4 + i % 3 * 6.4,
        -2.2 + i ~/ 3 * 6.1,
        2.1,
        i == 8 ? FigurePen.coral : FigurePen.paper,
      );
    }
    pen.circle(13, 8, 5.94, skin);
    canvas.restore();
    pen.circle(8 + 5 * press, -11 - 3 * press, 6.2, skin);
  }
  canvas.restore();
}

final _cloud = FigurePen.curls(const [
  (17, -51, 11),
  (20, -65, 11),
  (13, -78.5, 11),
  (0, -83, 11),
]);

final _blouse = Path.combine(
  PathOperation.intersect,
  FigurePen.shoulders(),
  Path()..addPolygon(const [
    Offset(-17, -44),
    Offset(17, -44),
    Offset(0, -9),
  ], true),
);

/// Books that hop, the top one highest.
void drawLibrarian(FigurePen pen, Wear wear) {
  const skin = Color(0xFFA9714A);
  const hair = Color(0xFF231717);
  const cardigan = Color(0xFFC4648F);
  final canvas = pen.canvas;
  final pose = pen.pose;
  pen
    ..shape(_cloud, hair)
    ..body(cardigan)
    ..shape(_blouse, wear.deep)
    ..neckline(wear.pale, skin)
    ..neck(skin)
    ..head(skin, ears: false)
    ..hairline(
      hair,
      fringe: const [Offset(-19, -63.5), Offset(-6, -73), Offset(19, -66.5)],
    )
    ..face(skin);
  if (pen.portrait) return;
  final low = -7.5 + 7.5 * pen.raise;
  for (final side in const [-1.0, 1.0]) {
    pen.arm(
      Offset(side * 27, -12),
      Offset(side * 25.5, low - 1),
      elbow: Offset(side * 25.5, low + 16),
      sleeve: cardigan,
      wrist: 0,
      folded: 1,
      skin: skin,
    );
  }
  for (final (i, (half, cover)) in const [
    (28.0, Color(0xFF2F6F8F)),
    (25.0, Color(0xFFE7D8B8)),
    (27.0, FigurePen.coral),
  ].indexed) {
    final hop = pose.hop(i * .08, .5 + i * .08);
    canvas
      ..save()
      ..translate(0, low - i * 7.8 - hop * (3 + i * 6))
      ..rotate(hop * (i - 1) * .1);
    pen
      ..box(-half, -7.6, half, .3, cover, 2.4)
      ..box(-half + 6, -7.6, -half + 9, .3, Colors.white70);
    canvas.restore();
  }
  pen
    ..circle(-25.5, low - 1, 6.4, skin)
    ..circle(25.5, low - 1, 6.4, skin);
}

final _cap = Path()
  ..moveTo(-20, -4)
  ..cubicTo(-31, -21, -15, -24, 0, -24)
  ..cubicTo(15, -24, 31, -21, 20, -4)
  ..close();

/// Curls up with the smile under it.
final _moustache = Path()
  ..moveTo(0, -1.6)
  ..quadraticBezierTo(5, -3.4, 8, .2)
  ..quadraticBezierTo(9.6, .8, 11.4, -1.6)
  ..quadraticBezierTo(11.4, 3.4, 6, 3)
  ..quadraticBezierTo(2, 3, 0, 1.4)
  ..quadraticBezierTo(-2, 3, -6, 3)
  ..quadraticBezierTo(-11.4, 3.4, -11.4, -1.6)
  ..quadraticBezierTo(-9.6, .8, -8, .2)
  ..quadraticBezierTo(-5, -3.4, 0, -1.6)
  ..close();

/// Turns the wheel and tips the cap.
void drawDriver(FigurePen pen, Wear wear) {
  const skin = Color(0xFFF1CBA8);
  const hair = Color(0xFF7A6150);
  final canvas = pen.canvas;
  final pose = pen.pose;
  final tip = pen.raise;
  pen
    ..body(wear.pale, half: 35)
    ..collar(tie: wear.deep)
    ..neck(skin, to: -32)
    ..head(skin)
    ..hairline(
      hair,
      fringe: const [
        Offset(-19, -56),
        Offset(-16, -68),
        Offset(-9, -74),
        Offset(9, -74),
        Offset(16, -68),
        Offset(19, -56),
      ],
    )
    ..face(
      skin,
      // Dark enough to be a mouth under so much moustache.
      lips: const Color(0xFF4C2820),
      inside: const Color(0xFF3A1815),
      teeth: FigurePen.paper,
    );
  final lip = const Offset(0, -56) + pen.turned();
  canvas
    ..save()
    ..translate(lip.dx, lip.dy);
  pen.shape(_moustache, hair);
  canvas.restore();
  final brim = pen.turned() * .35;
  // The hand is there before the cap moves.
  final lift = ((tip - .55) / .45).clamp(0.0, 1.3);
  final cap = Offset(-lift, -71 - 4.6 * lift);
  final tilt = -.16 * lift;
  canvas
    ..save()
    ..translate(cap.dx, cap.dy)
    ..rotate(tilt);
  pen
    ..shape(_cap, wear.pale)
    ..box(-20.6, -11, 20.6, -3.4, wear.deep, 3)
    ..circle(brim.dx, -17, 3.6, wear.cloth)
    ..shape(
      Path()
        ..moveTo(-20, -4.4)
        ..quadraticBezierTo(brim.dx * 2, 5 + brim.dy, 20, -4.4)
        ..quadraticBezierTo(0, -2, -20, -4.4)
        ..close(),
      Color.lerp(wear.deep, FigurePen.ink, .6)!,
    );
  canvas.restore();
  // One hand goes from the wheel to the end of the brim, and stays on it.
  final turn = pose.hop(0, .7) * -.7;
  final reach = (tip / .55).clamp(0.0, 1.0);
  final hand = pen.swing(
    const Offset(14, -25),
    const Offset(46, -40),
    cap +
        Offset(
          21 * math.cos(tilt) + 3 * math.sin(tilt),
          21 * math.sin(tilt) - 3 * math.cos(tilt),
        ),
    reach,
  );
  final other =
      const Offset(0, -17) + Offset.fromDirection(math.pi + .52 + turn, 16);
  if (!pen.portrait) {
    pen
      ..arm(
        const Offset(-29, -12),
        other,
        elbow: const Offset(-29, 6),
        sleeve: wear.pale,
        folded: 1,
        skin: skin,
      )
      ..arm(
        const Offset(29, -12),
        hand,
        elbow: pen.swing(
          const Offset(29, 6),
          const Offset(44, -16),
          const Offset(41, -42),
          reach,
        ),
        sleeve: wear.pale,
        folded: 1 - reach,
        skin: skin,
      );
  }
  for (final side in const [-1.0, 1.0]) {
    canvas
      ..save()
      ..translate(side * 24.5, -25.6)
      ..rotate(side * .5);
    pen
      ..box(-5.2, -2.3, 5.2, 2.3, wear.deep, 1.2)
      ..box(side * 2.4 - .8, -3, side * 2.4 + .8, 3, wear.pale);
    canvas.restore();
  }
  if (pen.portrait) return;
  canvas
    ..save()
    ..translate(0, -17)
    ..rotate(turn);
  canvas.drawCircle(Offset.zero, 16, pen.line(FigurePen.iron, 4.4));
  for (final spoke in const [0.0, 2.1, 4.18]) {
    canvas.drawLine(
      Offset.zero,
      Offset(math.sin(spoke), math.cos(spoke)) * 16,
      pen.line(FigurePen.iron, 3.6),
    );
  }
  pen.circle(0, 0, 4.4, FigurePen.iron);
  canvas.restore();
  pen
    ..circle(other.dx, other.dy, 6.2, skin)
    ..circle(hand.dx, hand.dy, 6.2, skin);
}

final _dome = Path()
  ..moveTo(-11.5, -6)
  ..arcToPoint(
    const Offset(11.5, -6),
    radius: const Radius.elliptical(11.5, 11.8),
  )
  ..close();

/// Rings for attention, and has yours.
void drawFrontDesk(FigurePen pen, Wear wear) {
  const skin = Color(0xFF6F4630);
  const hair = Color(0xFF17110F);
  const jacket = Color(0xFF6C90B8);
  const chrome = Color(0xFF93A5BD);
  final canvas = pen.canvas;
  final pose = pen.pose;
  pen
    ..circle(0, -87, 9.4, hair)
    ..body(jacket)
    ..collar(shirt: FigurePen.coral, depth: -3)
    ..neck(skin, to: -32)
    ..lapels(wear.deep)
    ..head(skin)
    ..hairline(
      hair,
      fringe: const [
        Offset(-19, -64),
        Offset(-12, -73),
        Offset(12, -73),
        Offset(19, -64),
      ],
      thick: 3,
    )
    ..face(skin, lips: const Color(0xFF2E1610), blushing: 0);
  final turn = pen.turned();
  final mike = Offset(9 + turn.dx, -46.5 + turn.dy * .5);
  canvas
    ..drawArc(
      const Rect.fromLTRB(-20.9, -86, 20.9, -40),
      math.pi * 1.02,
      math.pi * .96,
      false,
      pen.line(chrome, 3),
    )
    ..drawPath(
      Path()
        ..moveTo(21, -58)
        ..quadraticBezierTo(20.5, -45, mike.dx, mike.dy),
      pen.line(chrome, 2.6),
    );
  pen
    ..circle(mike.dx, mike.dy, 2.2, chrome)
    ..box(-25, -68, -17.6, -54, chrome, 3.5)
    ..box(17.6, -68, 25, -54, chrome, 3.5);
  if (pen.portrait) return;

  pen.arm(
    const Offset(-25, -17),
    pen.swing(
      const Offset(-26, 14),
      const Offset(-44, -20),
      Offset(-39.2 + 3.2 * pose.wave(), -59.5),
    ),
    elbow: pen.swing(
      const Offset(-26, 2),
      const Offset(-44, -10),
      const Offset(-41.5, -28.5),
    ),
    sleeve: jacket,
    skin: skin,
    open: pen.open,
  );
  // It hops on her hand, and rings when it lands.
  final hop = pose.hop(0, .24);
  final ring = pose.hop(.2, .7);
  pen.arm(
    const Offset(27, -12),
    const Offset(22, -5),
    elbow: const Offset(27, 14),
    sleeve: jacket,
    folded: 1,
    skin: skin,
  );
  canvas
    ..save()
    ..translate(22, -9.5 - 5 * hop)
    ..rotate(ring * pose.wave(6) * .1);
  pen
    ..box(-1.2, -21, 1.2, -16, FigurePen.iron)
    ..box(-3.6, -22.6, 3.6, -20, FigurePen.iron, 1.3)
    ..shape(_dome, FigurePen.steel)
    ..box(-13, -6.6, 13, -3.6, chrome, 1.5)
    ..box(-9.5, -4, 9.5, 0, FigurePen.iron, 1.5);
  canvas.drawArc(
    const Rect.fromLTRB(-8, -14.6, 8, .5),
    math.pi * 1.08,
    math.pi * .27,
    false,
    pen.line(Colors.white, 2.2),
  );
  if (ring > 0) {
    for (final a in const [0.0, .4, .8]) {
      final way = Offset(math.sin(a), -math.cos(a));
      canvas.drawLine(
        const Offset(0, -6) + way * (20 + 4 * ring),
        const Offset(0, -6) + way * (22 + 8 * ring),
        pen.line(wear.deep, 2.8 * ring),
      );
    }
  }
  canvas.restore();
}
