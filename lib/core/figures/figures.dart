import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../data/models/people.dart';
import '../motion/motion.dart';
import '../theme/theme.dart';
import 'figure.dart';
import 'figures_office.dart';

/// Draws the person who stands for [role], and what they do when they are
/// picked. Sizes and places are those of [FigurePen].
///
/// A [portrait] is only them: nothing in their hands and nobody at their side.
void drawFigure(Canvas canvas, Role role, Pose pose, {bool portrait = false}) {
  final wear = _wardrobe[role.index];
  final pen = FigurePen(canvas, pose, portrait: portrait);
  switch (role) {
    case Role.student:
      _student(pen, wear);
    case Role.parent:
      _parent(pen, wear);
    case Role.teacher:
      _teacher(pen, wear);
    case Role.admin:
      _principal(pen, wear);
    case Role.accountant:
      drawAccountant(pen, wear);
    case Role.librarian:
      drawLibrarian(pen, wear);
    case Role.driver:
      drawDriver(pen, wear);
    case Role.frontDesk:
      drawFrontDesk(pen, wear);
  }
}

final List<Wear> _wardrobe = [
  for (final role in Role.values) _wear(roleAccent(role, Brightness.light)),
];

Wear _wear(Color day) => (
  // A little lighter than the hill of the same colour that they stand behind.
  cloth: Color.lerp(day, Colors.white, .13)!,
  deep: Color.lerp(day, const Color(0xFF0B0D14), .34)!,
  pale: Color.lerp(day, Colors.white, .74)!,
);

/// Curls all round the top and down to the chin.
final _curls = FigurePen.curls(const [
  (0, -79, 8.6),
  (8, -77.5, 8.6),
  (14.5, -72, 8.4),
  (18.2, -64, 8.4),
  (19, -55, 8.2),
  (18.4, -46.5, 7.8),
  (11, -45, 7),
]);

/// The curls that fall in front of her face.
final _locks = FigurePen.curls(const [(19.3, -59, 5), (19.2, -50.5, 5)]);

/// A bag on her back, and a hand up in class.
void _student(FigurePen pen, Wear wear) {
  const skin = Color(0xFFC68A5E);
  const hair = Color(0xFF2A1C1A);
  final canvas = pen.canvas;
  final pose = pen.pose;
  canvas
    ..save()
    ..translate(3 * pen.raise, 0);
  pen
    // Darker than its straps, or the two would be a waistcoat.
    ..box(-27, -46, 27, 40, const Color(0xFFC4593F), 13)
    ..shape(_curls, hair)
    ..body(wear.cloth, half: 29, top: -31);
  if (!pen.portrait) {
    pen.arm(
      const Offset(-23, -9),
      pen.swing(
        const Offset(-23, 20),
        const Offset(-45, -22),
        Offset(-36.3 + 3 * pose.wave(), -72.5),
      ),
      elbow: pen.swing(
        const Offset(-23, 6),
        const Offset(-42, -10),
        const Offset(-36, -41),
      ),
      sleeve: wear.cloth,
      skin: skin,
      open: pen.open,
    );
  }
  for (final side in const [-1.0, 1.0]) {
    canvas.drawLine(
      Offset(side * 17, -28),
      Offset(side * 19, 60),
      pen.line(FigurePen.coral, 6.5),
    );
  }
  if (!pen.portrait) {
    // It holds the strap.
    pen.arm(
      const Offset(23, 17),
      const Offset(18, -12),
      elbow: const Offset(23, 17),
      sleeve: wear.cloth,
      folded: 1,
      skin: skin,
    );
  }
  pen.neckline(wear.deep, skin, half: 29, top: -31, wide: 14, thick: 5);
  for (final side in const [-1.0, 1.0]) {
    canvas.drawLine(
      Offset(side * 4, -21),
      Offset(side * 4.4, -13),
      pen.line(wear.pale, 1.6),
    );
  }
  pen
    ..neck(skin, from: -45, to: -26)
    ..head(skin, y: -58, r: 18.5, ears: false)
    ..hairline(
      hair,
      y: -58,
      r: 18.5,
      fringe: const [
        Offset(-18, -54),
        Offset(-14, -65),
        Offset(7, -73),
        Offset(15, -66),
        Offset(18, -56),
      ],
    )
    ..face(skin, y: -57, r: 18.5)
    ..shape(_locks, hair);
  canvas.restore();
}

/// A tuft that will not lie down.
final _tuft = Path()
  ..moveTo(-4, -35)
  ..cubicTo(-4.5, -39.5, -1, -42.4, 4.6, -42.6)
  ..cubicTo(2.4, -40.6, 2.2, -38, 5, -34.6)
  ..close();

/// With a small one at their side, who waves.
void _parent(FigurePen pen, Wear wear) {
  const skin = Color(0xFFC68A5E);
  const hair = Color(0xFF3F261C);
  final canvas = pen.canvas;
  final pose = pen.pose;
  canvas.save();
  if (!pen.portrait) canvas.translate(-8, 0);
  pen
    ..box(-22.5, -85.6, 22.5, -30, hair, 22.5)
    ..body(wear.cloth, half: 31)
    ..neckline(wear.pale, skin, half: 31)
    ..neck(skin)
    ..head(skin, ears: false)
    ..hairline(
      hair,
      r: 20,
      fringe: const [Offset(-20, -58), Offset(-13, -70), Offset(12, -79)],
    )
    ..face(skin);
  canvas.restore();
  if (pen.portrait) return;

  canvas
    ..save()
    // On the tips of their toes.
    ..translate(23, -9 * pose.raise);
  if (pose.isUp) {
    pen.raiseArm(
      const Offset(8.4, -6.5),
      out: 25 - 8 * pose.wave(4),
      long: 22,
      sleeve: _smallShirt,
      skin: _smallSkin,
      width: 7,
    );
  }
  canvas
    ..save()
    ..scale(.44);
  pen.body(_smallShirt);
  canvas.restore();
  _smallHead(pen);
  canvas.restore();
}

const _smallShirt = Color(0xFF3F7BE8);
const _smallSkin = Color(0xFFD39A6D);

void _smallHead(FigurePen pen) {
  const hair = Color(0xFF3F261C);
  pen
    ..shape(_tuft, hair)
    ..head(_smallSkin, y: -24, r: 12)
    ..hairline(
      hair,
      y: -24,
      r: 12,
      thick: 1.4,
      fringe: const [Offset(-12, -25), Offset(-1, -29), Offset(12, -27)],
    )
    ..face(_smallSkin, y: -23.4, r: 12);
}

/// A portrait of the small one, with a head as large as everybody else's.
void drawSmallOne(Canvas canvas) {
  final pen = FigurePen(canvas, const Pose(), portrait: true);
  canvas
    ..save()
    ..translate(0, -24)
    ..scale(19 / 12)
    ..save()
    ..translate(0, 3)
    ..scale(.5);
  pen
    ..body(_smallShirt, half: 36)
    ..neckline(
      const Color(0xFF1C4FB4),
      _smallSkin,
      half: 36,
      wide: 14,
      thick: 4.5,
    );
  canvas.restore();
  _smallHead(pen);
  canvas.restore();
}

/// The tick: down from the first to the second, and up to the last.
const _tick = [Offset(25, -70), Offset(30.5, -63.5), Offset(40, -77)];

/// Marks the air with a red tick.
void _teacher(FigurePen pen, Wear wear) {
  const skin = Color(0xFF7D4D30);
  const hair = Color(0xFF1E1614);
  const red = Color(0xFFD3202B);
  final canvas = pen.canvas;
  final pose = pen.pose;
  final up = math.min(1.0, pen.raise);
  // Makes room for the tick.
  final aside = 4.5 * up;
  canvas
    ..save()
    ..translate(-aside, 0);
  pen
    ..body(wear.cloth, half: 34)
    ..collar(shirt: wear.pale, tie: wear.deep)
    ..neck(skin, to: -32)
    ..head(skin)
    ..hairline(
      hair,
      fringe: const [
        Offset(-19, -60),
        Offset(-16.5, -72.5),
        Offset(16.5, -72.5),
        Offset(19, -60),
      ],
    );
  pen
    ..beard(hair)
    ..face(
      skin,
      lips: const Color(0xFFF3D9C8),
      inside: const Color(0xFF9C4A3C),
      blushing: 0,
    );
  final at = const Offset(0, -61) + pen.turned();
  final frame = pen.line(FigurePen.paper, 1.7);
  canvas
    ..drawCircle(at + const Offset(-7.6, 0), 6.3, frame)
    ..drawCircle(at + const Offset(7.6, 0), 6.3, frame)
    ..drawLine(at + const Offset(-1, -1), at + const Offset(1, -1), frame);
  if (pen.portrait) return canvas.restore();

  // Somebody's work, with a tick on it. He holds it still when he moves.
  final corner = Offset(aside - 29.5, -10.5);
  pen.arm(
    const Offset(-28, 17),
    corner,
    elbow: const Offset(-28, 17),
    sleeve: wear.cloth,
    folded: 1,
    cuff: wear.pale,
    skin: skin,
  );
  canvas
    ..save()
    ..translate(aside - 18.5, -20.5)
    ..rotate(-.1);
  pen.box(-12, -15.5, 12, 15.5, FigurePen.paper, 1.4);
  final words = pen.line(const Color(0xFF9AA5B5), 1.8);
  canvas
    ..drawLine(const Offset(-7.5, -10.5), const Offset(5, -10.5), words)
    ..drawLine(const Offset(-7.5, -5.7), const Offset(7.5, -5.7), words)
    ..drawLine(const Offset(-7.5, -.9), const Offset(1, -.9), words);
  final mark = pen.line(red, 3);
  canvas
    ..drawLine(const Offset(-3.5, 5), const Offset(-.5, 8.5), mark)
    ..drawLine(const Offset(-.5, 8.5), const Offset(6.5, .5), mark)
    ..restore();
  pen.circle(corner.dx, corner.dy, 6.4, skin);

  // The pen goes over to where the tick starts, and then along it.
  final [start, low, end] = _tick;
  final down = (low - start).distance;
  final long = (end - low).distance;
  final drawn = (down + long) * pose.part(.26, .62);
  final nib = switch (drawn) {
    0 => Offset.lerp(end, start, Motion.move.transform(pose.part(0, .26)))!,
    _ when drawn < down => Offset.lerp(start, low, drawn / down)!,
    _ => Offset.lerp(low, end, (drawn - down) / long)!,
  };
  // The tick is gone as soon as he lowers his arm, or starts another.
  final wet =
      ((pen.raise - .6) / .3).clamp(0.0, 1.0) *
      (drawn > 0 ? 1 : 1 - pose.part(0, .12));
  // Any thinner, it would only flicker.
  if (wet > .1) {
    final ink = pen.line(red, 5 * wet);
    if (drawn == 0) {
      canvas
        ..drawLine(start, low, ink)
        ..drawLine(low, end, ink);
    } else if (drawn < down) {
      canvas.drawLine(start, nib, ink);
    } else {
      canvas
        ..drawLine(start, low, ink)
        ..drawLine(low, nib, ink);
    }
  }
  final hand = pen.swing(
    const Offset(6, -12),
    const Offset(46, -26),
    nib + const Offset(4.6, 13),
    up,
  );
  canvas
    ..save()
    ..translate(hand.dx, hand.dy)
    ..rotate(-.75 * (1 - up));
  canvas
    ..drawLine(
      const Offset(1, 4),
      const Offset(-3.6, -10.5),
      pen.line(FigurePen.iron, 3.4),
    )
    ..drawLine(
      const Offset(-3.6, -10.5),
      const Offset(-4.4, -12.6),
      pen.line(red, 2.4),
    )
    ..restore();
  pen.arm(
    const Offset(28, -12),
    hand,
    elbow: pen.swing(
      const Offset(28, 5),
      const Offset(44, -12),
      Offset(39, nib.dy + 35),
      up,
    ),
    sleeve: wear.cloth,
    folded: 1 - up,
    cuff: wear.pale,
    skin: skin,
  );
  canvas.restore();
}

/// A bob that ends just under the chin.
final _bob = Path()
  ..moveTo(-23, -44)
  ..cubicTo(-26, -61, -25, -87.5, 0, -87.5)
  ..cubicTo(25, -87.5, 26, -61, 23, -44)
  ..quadraticBezierTo(22.2, -38.5, 16.5, -38.5)
  ..lineTo(-16.5, -38.5)
  ..quadraticBezierTo(-22.2, -38.5, -23, -44)
  ..close();

final _streak = Path()
  ..moveTo(10, -83)
  ..cubicTo(-3, -85, -16, -75, -20.2, -56)
  ..cubicTo(-15.5, -70, -6, -79.5, 10, -83)
  ..close();

/// Hangs from the hand at (0, 0).
final _bell = Path()
  ..moveTo(-4.4, 6)
  ..quadraticBezierTo(0, 3, 4.4, 6)
  ..cubicTo(5.4, 14, 7, 17, 9.6, 20)
  ..lineTo(-9.6, 20)
  ..cubicTo(-7, 17, -5.4, 14, -4.4, 6)
  ..close();

/// Rings the bell.
void _principal(FigurePen pen, Wear wear) {
  const skin = Color(0xFFEFC7A2);
  const hair = Color(0xFF2E2733);
  const silver = Color(0xFFC4C8D4);
  final canvas = pen.canvas;
  final pose = pen.pose;
  canvas
    ..save()
    ..translate(5 * pen.raise, 0);
  pen
    ..shape(_bob, hair)
    ..body(wear.cloth)
    ..collar(depth: -3)
    ..neck(skin, to: -32)
    ..lapels(wear.deep)
    ..head(skin, ears: false)
    ..hairline(
      hair,
      r: 20,
      thick: 4,
      fringe: const [
        Offset(-20, -52),
        Offset(-16, -68),
        Offset(8, -77),
        Offset(17, -67),
        Offset(20, -52),
      ],
    )
    ..shape(_streak, silver)
    ..face(skin)
    ..circle(13.2, -29.5, 2.4, wear.pale);
  if (!pen.portrait) {
    final swing = pose.wave();
    final hand = pen.swing(
      const Offset(-16, -30),
      const Offset(-36, -38),
      Offset(-30.5, -73 + swing),
    );
    pen.arm(
      const Offset(-27, -12),
      hand,
      elbow: pen.swing(
        const Offset(-27, 4),
        const Offset(-42, -12),
        const Offset(-34, -44),
      ),
      sleeve: wear.cloth,
      folded: 1 - pose.joy,
      cuff: FigurePen.paper,
      skin: skin,
    );
    canvas
      ..save()
      ..translate(hand.dx, hand.dy)
      ..rotate(pen.raise * (.55 + .32 * swing));
    pen
      ..circle(-swing * 3, 22.5, 2.8, const Color(0xFF7D4E17))
      ..box(-2.5, -9, 2.5, 7, FigurePen.wood, 2.5)
      ..shape(_bell, const Color(0xFFC98A2F))
      ..box(-10.5, 18.8, 10.5, 21.8, const Color(0xFFA0661C), 1.5)
      ..circle(0, 0, 6.5, skin);
    canvas.restore();
  }
  canvas.restore();
}
