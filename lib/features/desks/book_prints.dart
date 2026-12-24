import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../data/data.dart';
import 'print_tools.dart';

/// Paints the picture on a cover. One unit is the width of the cover, and the
/// picture fills the space below the title, from about .72 to 1.38 down.
void paintPrint(Canvas c, Genre genre, int variant, CoverInks ink) {
  switch (genre) {
    case Genre.adventure:
      variant == 0 ? _ship(c, ink) : _mountains(c, ink);
    case Genre.classic:
      variant == 0 ? _gate(c, ink) : _tree(c, ink);
    case Genre.fantasy:
      _castle(c, ink, flip: variant == 1);
    case Genre.mystery:
      variant == 0 ? _lens(c, ink) : _doorway(c, ink);
    case Genre.science:
      variant == 0 ? _orbits(c, ink) : _flask(c, ink);
    case Genre.history:
      _temple(c, ink);
    case Genre.poetry:
      variant == 0 ? _branch(c, ink) : _bird(c, ink);
    case Genre.biography:
      _portrait(c, ink);
  }
}

void _waves(Canvas c, double top, Color color, {double shift = 0}) {
  final path = Path()..moveTo(-.2, 1.5);
  path.lineTo(-.2, top);
  for (var x = -.2 + shift; x < 1.2; x += .2) {
    path.quadraticBezierTo(x + .1, top + .06, x + .2, top);
  }
  c.drawPath(
    path
      ..lineTo(1.4, 1.5)
      ..close(),
    inkFill(color),
  );
}

void _ship(Canvas c, CoverInks i) {
  c.drawCircle(const Offset(.73, .84), .125, inkFill(i.pop));
  _waves(c, 1.17, i.mist, shift: -.1);
  c
    ..drawPath(polygon([(.52, .74), (.52, 1.1), (.79, 1.1)]), inkFill(i.foil))
    ..drawPath(polygon([(.48, .84), (.48, 1.1), (.27, 1.1)]), inkFill(i.foil))
    ..drawPath(
      polygon([(.24, 1.135), (.82, 1.135), (.71, 1.26), (.34, 1.26)]),
      inkFill(i.foil),
    );
  _waves(c, 1.23, i.shade);
}

void _mountains(Canvas c, CoverInks i) {
  c
    ..drawCircle(const Offset(.27, .87), .085, inkFill(i.pop))
    ..drawPath(polygon([(.32, 1.4), (.74, .82), (1.2, 1.4)]), inkFill(i.mist))
    ..drawPath(polygon([(-.2, 1.4), (.36, .93), (.86, 1.4)]), inkFill(i.foil))
    ..drawPath(
      polygon([
        (.36, .93),
        (.5, 1.06),
        (.41, 1.045),
        (.36, 1.1),
        (.3, 1.05),
        (.215, 1.055),
      ]),
      inkFill(i.pop),
    )
    ..drawPath(
      Path()
        ..moveTo(0, 1.27)
        ..quadraticBezierTo(.5, 1.16, 1, 1.3)
        ..lineTo(1, 1.5)
        ..lineTo(0, 1.5)
        ..close(),
      inkFill(i.shade),
    );
}

void _gate(Canvas c, CoverInks i) {
  for (final (x, y, r) in const [
    (.12, 1.2, .16),
    (.2, .98, .1),
    (.9, 1.18, .17),
    (.82, .97, .1),
  ]) {
    c.drawCircle(Offset(x, y), r, inkFill(i.mist));
  }
  c
    ..drawPath(arch(.26, .8, .74, 1.4), inkFill(i.foil))
    ..drawPath(arch(.31, .85, .69, 1.4), inkFill(i.shade))
    ..drawLine(
      const Offset(.5, .87),
      const Offset(.5, 1.4),
      inkLine(i.foil, .02),
    )
    ..drawLine(
      const Offset(.32, 1.1),
      const Offset(.68, 1.1),
      inkLine(i.foil, .02),
    )
    ..drawCircle(const Offset(.445, 1.18), .024, inkFill(i.pop))
    ..drawCircle(const Offset(.555, 1.18), .024, inkFill(i.pop));
  for (final (x, y) in const [
    (.1, 1.12),
    (.2, 1.25),
    (.17, .97),
    (.86, 1.08),
    (.92, 1.24),
    (.83, .94),
  ]) {
    c.drawCircle(Offset(x, y), .03, inkFill(i.pop));
  }
}

void _tree(Canvas c, CoverInks i) {
  c
    ..drawOval(const Rect.fromLTWH(-.2, 1.24, 1.4, .5), inkFill(i.shade))
    ..drawLine(
      const Offset(.5, 1.28),
      const Offset(.5, 1.0),
      inkLine(i.foil, .055),
    )
    ..drawLine(
      const Offset(.5, 1.14),
      const Offset(.62, 1.03),
      inkLine(i.foil, .03),
    )
    ..drawCircle(const Offset(.34, 1.0), .15, inkFill(i.mist))
    ..drawCircle(const Offset(.67, .98), .16, inkFill(i.mist))
    ..drawCircle(const Offset(.5, .89), .17, inkFill(i.foil));
  for (final (x, y) in const [(.33, 1.03), (.7, .95), (.55, .87), (.44, .82)]) {
    c.drawCircle(Offset(x, y), .032, inkFill(i.pop));
  }
}

void _castle(Canvas c, CoverInks i, {required bool flip}) {
  c.save();
  if (flip) {
    c
      ..translate(1, 0)
      ..scale(-1, 1);
  }
  drawCrescent(c, const Offset(.26, .86), .115, i.foil);
  drawStar(c, const Offset(.52, .8), .045, i.foil);
  drawStar(c, const Offset(.86, .8), .055, i.pop);
  drawStar(c, const Offset(.14, 1.09), .035, i.pop);
  c.drawPath(
    Path()
      ..moveTo(0, 1.3)
      ..quadraticBezierTo(.62, 1.02, 1, 1.24)
      ..lineTo(1, 1.5)
      ..lineTo(0, 1.5)
      ..close(),
    inkFill(i.mist),
  );
  for (final (x, top, w) in const [
    (.46, 1.02, .1),
    (.57, .92, .13),
    (.71, 1.0, .11),
  ]) {
    c
      ..drawRect(Rect.fromLTRB(x, top, x + w, 1.3), inkFill(i.foil))
      ..drawPath(
        polygon([(x - .025, top), (x + w / 2, top - .13), (x + w + .025, top)]),
        inkFill(i.pop),
      );
  }
  c
    ..drawPath(arch(.6, 1.12, .67, 1.3), inkFill(i.shade))
    ..drawPath(
      Path()
        ..moveTo(0, 1.36)
        ..quadraticBezierTo(.5, 1.2, 1, 1.33)
        ..lineTo(1, 1.5)
        ..lineTo(0, 1.5)
        ..close(),
      inkFill(i.shade),
    )
    ..restore();
}

void _lens(Canvas c, CoverInks i) {
  const at = Offset(.46, 1.0);
  c
    ..drawLine(
      const Offset(.63, 1.16),
      const Offset(.83, 1.34),
      inkLine(i.foil, .085),
    )
    ..drawCircle(at, .235, inkFill(i.shade));
  for (final r in const [.045, .095, .145]) {
    c.drawArc(
      Rect.fromCircle(center: at.translate(0, .045), radius: r),
      math.pi * .96,
      math.pi * 1.08,
      false,
      inkLine(i.pop, .021),
    );
  }
  c.drawCircle(at, .235, inkLine(i.foil, .05));
}

void _doorway(Canvas c, CoverInks i) {
  c
    ..drawRect(const Rect.fromLTRB(.34, .8, .66, 1.28), inkFill(i.pop))
    ..drawPath(
      polygon([(.34, 1.28), (.66, 1.28), (.93, 1.5), (.07, 1.5)]),
      inkFill(i.mist),
    )
    ..drawPath(
      polygon([(.34, .8), (.5, .87), (.5, 1.36), (.34, 1.28)]),
      inkFill(i.shade),
    )
    ..drawCircle(const Offset(.465, 1.11), .017, inkFill(i.foil))
    ..drawPath(
      Path()
        ..moveTo(.325, 1.28)
        ..lineTo(.325, .785)
        ..lineTo(.675, .785)
        ..lineTo(.675, 1.28),
      inkLine(i.foil, .03),
    );
}

void _orbits(Canvas c, CoverInks i) {
  const at = Offset(.5, 1.07);
  for (final r in const [.17, .29, .42]) {
    c.drawCircle(at, r, inkLine(i.mist, .016));
  }
  Offset on(double r, double turn) =>
      at + Offset(math.cos(turn), math.sin(turn)) * r;
  c
    ..drawCircle(at, .088, inkFill(i.pop))
    ..drawCircle(on(.17, -2.2), .032, inkFill(i.foil))
    ..drawCircle(on(.29, -.55), .052, inkFill(i.foil))
    ..drawCircle(on(.42, 2.75), .042, inkFill(i.pop));
  final big = on(.42, -2.45);
  c.drawCircle(big, .068, inkFill(i.foil));
  c
    ..save()
    ..translate(big.dx, big.dy)
    ..rotate(-.5)
    ..drawOval(
      Rect.fromCenter(center: Offset.zero, width: .26, height: .062),
      inkLine(i.foil, .016),
    )
    ..restore();
}

void _flask(Canvas c, CoverInks i) {
  final glass = Path()
    ..moveTo(.42, .8)
    ..lineTo(.42, .98)
    ..lineTo(.23, 1.25)
    ..quadraticBezierTo(.2, 1.33, .29, 1.33)
    ..lineTo(.71, 1.33)
    ..quadraticBezierTo(.8, 1.33, .77, 1.25)
    ..lineTo(.58, .98)
    ..lineTo(.58, .8)
    ..close();
  c
    ..drawPath(glass, inkFill(i.mist))
    ..save()
    ..clipPath(glass)
    ..drawRect(const Rect.fromLTRB(0, 1.14, 1, 1.5), inkFill(i.pop))
    ..drawCircle(const Offset(.43, 1.23), .032, inkFill(i.foil))
    ..drawCircle(const Offset(.57, 1.26), .022, inkFill(i.foil))
    ..restore()
    ..drawPath(glass, inkLine(i.foil, .032))
    ..drawLine(
      const Offset(.37, .8),
      const Offset(.63, .8),
      inkLine(i.foil, .05),
    )
    ..drawCircle(const Offset(.6, .7), .024, inkFill(i.foil))
    ..drawCircle(const Offset(.7, .77), .034, inkLine(i.foil, .014));
}

void _temple(Canvas c, CoverInks i) {
  c
    ..drawCircle(const Offset(.5, .98), .3, inkFill(i.mist))
    ..drawRect(const Rect.fromLTRB(0, 1.3, 1, 1.5), inkFill(i.shade))
    ..drawPath(polygon([(.14, .93), (.5, .76), (.86, .93)]), inkFill(i.foil))
    ..drawRect(const Rect.fromLTRB(.18, .95, .82, .99), inkFill(i.foil))
    ..drawRect(const Rect.fromLTRB(.17, 1.23, .83, 1.27), inkFill(i.foil))
    ..drawRect(const Rect.fromLTRB(.11, 1.275, .89, 1.32), inkFill(i.foil))
    ..drawCircle(const Offset(.5, .87), .03, inkFill(i.pop));
  for (var k = 0; k < 4; k++) {
    final x = .215 + k * .165;
    c.drawRect(Rect.fromLTWH(x, 1.0, .075, .22), inkFill(i.foil));
  }
}

void _branch(Canvas c, CoverInks i) {
  Offset stem(double t) {
    final u = 1 - t;
    return const Offset(.24, 1.36) * (u * u) +
        const Offset(.3, 1.0) * (2 * u * t) +
        const Offset(.74, .78) * (t * t);
  }

  final path = Path()..moveTo(.24, 1.36);
  for (var t = .05; t <= 1.001; t += .05) {
    path.lineTo(stem(t).dx, stem(t).dy);
  }
  c.drawPath(path, inkLine(i.foil, .02));
  for (var k = 0; k < 5; k++) {
    final t = .2 + k * .17;
    final ahead = stem(t + .03) - stem(t);
    final angle = math.atan2(ahead.dy, ahead.dx);
    final size = .23 - k * .022;
    drawLeaf(c, stem(t), angle - .85, size, k == 2 ? i.pop : i.foil);
    drawLeaf(c, stem(t), angle + .85, size, k.isOdd ? i.mist : i.foil);
  }
  drawLeaf(c, stem(1), -.6, .15, i.pop);
}

void _bird(Canvas c, CoverInks i) {
  c
    ..drawCircle(const Offset(.5, 1.03), .29, inkFill(i.mist))
    ..drawLine(
      const Offset(.08, 1.27),
      const Offset(.92, 1.2),
      inkLine(i.foil, .024),
    )
    ..drawPath(
      Path()
        ..moveTo(.3, 1.04)
        ..quadraticBezierTo(.36, .85, .55, .87)
        ..quadraticBezierTo(.67, .88, .69, 1.0)
        ..quadraticBezierTo(.69, 1.2, .5, 1.21)
        ..quadraticBezierTo(.4, 1.21, .16, 1.33)
        ..quadraticBezierTo(.29, 1.17, .3, 1.04),
      inkFill(i.foil),
    )
    ..drawPath(polygon([(.67, .94), (.79, .98), (.68, 1.01)]), inkFill(i.pop))
    ..drawPath(
      Path()
        ..moveTo(.36, 1.05)
        ..quadraticBezierTo(.55, 1.0, .56, 1.1)
        ..quadraticBezierTo(.5, 1.18, .28, 1.2)
        ..close(),
      inkFill(i.pop),
    )
    ..drawCircle(const Offset(.6, .95), .018, inkFill(i.shade));
  drawLeaf(c, const Offset(.8, 1.21), -.9, .13, i.foil);
  drawLeaf(c, const Offset(.14, 1.265), -.7, .11, i.foil);
}

void _portrait(Canvas c, CoverInks i) {
  const frame = Rect.fromLTRB(.24, .73, .76, 1.34);
  c
    ..drawOval(frame, inkFill(i.mist))
    ..save()
    ..clipPath(Path()..addOval(frame))
    ..drawOval(const Rect.fromLTRB(.28, 1.13, .72, 1.7), inkFill(i.foil))
    ..drawPath(polygon([(.42, 1.1), (.58, 1.1), (.5, 1.25)]), inkFill(i.pop))
    ..drawOval(const Rect.fromLTRB(.4, .85, .6, 1.12), inkFill(i.foil))
    ..drawPath(
      Path()
        ..moveTo(.385, 1.0)
        ..quadraticBezierTo(.37, .81, .5, .81)
        ..quadraticBezierTo(.63, .81, .615, 1.0)
        ..quadraticBezierTo(.59, .9, .5, .9)
        ..quadraticBezierTo(.41, .9, .385, 1.0),
      inkFill(i.shade),
    )
    ..restore()
    ..drawOval(frame, inkLine(i.foil, .034));
}
