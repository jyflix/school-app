import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// How a badge is made as an enamel pin: an outline, coloured fields inside
/// it, and a mark on top. Everything sits in a box one unit wide and high.
class PinArt {
  const PinArt(
    this.outline,
    this.fields, {
    this.icon,
    this.text,
    this.mark = const Color(0xFFFFF6E5),
    this.at = const Offset(.5, .5),
    this.size = .42,
  });

  final Path outline;

  /// Back to front. A thin line of metal runs around each one.
  final List<(Path, Color)> fields;

  final IconData? icon;

  /// Instead of an icon.
  final String? text;
  final Color mark;

  /// Centre of the mark, and how tall it is.
  final Offset at;
  final double size;

  static PinArt of(String badgeId) => _art[badgeId] ?? _art['hundred']!;

  static final _art = <String, PinArt>{
    'sunrise': _sunrise(),
    'steady': _shield(),
    'fullmarks': _rosette(),
    'quiz': _hexagon(),
    'perfect': _star(),
    'focus': _dial(),
    'reader': _book(),
    'kind': _heart(),
    'club': _joined(),
    'curious': _speech(),
    'highnoon': _noon(),
    'hundred': _gem(),
  };
}

const _centre = Offset(.5, .5);
final _all = Path()..addRect(const Rect.fromLTWH(-1, -1, 3, 3));

Offset _polar(double angle, double radius, [Offset from = _centre]) =>
    from + Offset(math.sin(angle), -math.cos(angle)) * radius;

Path _poly(Iterable<Offset> points) =>
    Path()..addPolygon(points.toList(), true);

Path _disc(Offset centre, double radius) =>
    Path()..addOval(Rect.fromCircle(center: centre, radius: radius));

/// A wedge from the middle, wide enough to be cut off by the outline.
Path _wedge(double from, double to, [Offset at = _centre]) => _poly([
  at,
  _polar(from, 1.2, at),
  _polar((from + to) / 2, 1.4, at),
  _polar(to, 1.2, at),
]);

/// An arched window with the sun coming up over two hills.
PinArt _sunrise() {
  const horizon = Offset(.5, .7);
  return PinArt(
    Path()
      ..moveTo(.1, .94)
      ..lineTo(.1, .46)
      ..arcToPoint(const Offset(.9, .46), radius: const Radius.circular(.4))
      ..lineTo(.9, .94)
      ..close(),
    [
      (_all, const Color(0xFFF2875B)),
      for (var i = -2; i <= 2; i++)
        (
          _wedge(i * .56 - .14, i * .56 + .14, horizon),
          const Color(0xFFF9AF7C),
        ),
      (_disc(horizon, .21), const Color(0xFFFFE3A0)),
      (
        Path()..addOval(
          Rect.fromCenter(
            center: const Offset(.2, 1.02),
            width: 1.1,
            height: .62,
          ),
        ),
        const Color(0xFFA33E6E),
      ),
      (
        Path()..addOval(
          Rect.fromCenter(
            center: const Offset(.86, 1.1),
            width: 1,
            height: .62,
          ),
        ),
        const Color(0xFF6A2A5E),
      ),
    ],
  );
}

/// A shield split down the middle.
PinArt _shield() => PinArt(
  Path()
    ..moveTo(.5, .04)
    ..quadraticBezierTo(.7, .15, .91, .15)
    ..cubicTo(.95, .55, .8, .82, .5, .97)
    ..cubicTo(.2, .82, .05, .55, .09, .15)
    ..quadraticBezierTo(.3, .15, .5, .04)
    ..close(),
  [
    (_all, const Color(0xFF17864F)),
    (
      Path()..addRect(const Rect.fromLTWH(-1, -1, 1.5, 3)),
      const Color(0xFF2BB06E),
    ),
  ],
  icon: Symbols.back_hand_rounded,
  at: const Offset(.5, .47),
  size: .44,
);

/// A prize rosette with two ribbon tails.
PinArt _rosette() {
  const at = Offset(.5, .39);
  Path tail(double x, double lean) => _poly([
    Offset(x - .13, .5),
    Offset(x + .13, .5),
    Offset(x + .13 + lean, .97),
    Offset(x + lean, .87),
    Offset(x - .13 + lean, .97),
  ]);
  var outline = _disc(at, .32);
  for (var i = 0; i < 12; i++) {
    outline = Path.combine(
      PathOperation.union,
      outline,
      _disc(_polar(i * math.pi / 6, .29, at), .088),
    );
  }
  for (final t in [tail(.36, -.1), tail(.64, .1)]) {
    outline = Path.combine(PathOperation.union, outline, t);
  }
  return PinArt(
    outline,
    [
      (_all, const Color(0xFF9E1F33)),
      (_disc(at, .385), const Color(0xFFDB3A4B)),
      (_disc(at, .245), const Color(0xFFFFF1D6)),
    ],
    text: '100',
    mark: const Color(0xFF9E1F33),
    at: at,
    size: .25,
  );
}

/// A hexagon cut into six, with a bolt.
PinArt _hexagon() => PinArt(
  _poly([for (var i = 0; i < 6; i++) _polar(i * math.pi / 3, .47)]),
  [
    (_all, const Color(0xFF5B34C4)),
    for (var i = 0; i < 3; i++)
      (
        _wedge(i * math.pi * 2 / 3, i * math.pi * 2 / 3 + math.pi / 3),
        const Color(0xFF7F57E6),
      ),
  ],
  icon: Symbols.bolt_rounded,
  size: .56,
);

/// A five-pointed star, each arm folded down its middle.
PinArt _star() {
  const at = Offset(.5, .53);
  const step = math.pi / 5;
  double reach(int i) => i.isEven ? .52 : .26;
  return PinArt(
    _poly([for (var i = 0; i < 10; i++) _polar(i * step, reach(i), at)]),
    [
      (_all, const Color(0xFF0C7F86)),
      for (var i = 0; i < 10; i += 2)
        (
          _poly([
            at,
            _polar(i * step, .6, at),
            _polar((i + 1) * step, .26, at),
          ]),
          const Color(0xFF31B4B4),
        ),
      (_disc(at, .17), const Color(0xFFFFF1D6)),
    ],
    icon: Symbols.done_all_rounded,
    mark: const Color(0xFF0C5F66),
    at: at,
    size: .23,
  );
}

/// A dial with twelve marks and an hourglass.
PinArt _dial() => PinArt(
  _disc(_centre, .46),
  [
    (_all, const Color(0xFF1C2C5E)),
    for (var i = 0; i < 12; i++)
      (_disc(_polar(i * math.pi / 6, .375), .03), const Color(0xFFF4C98B)),
    (_disc(_centre, .285), const Color(0xFF3E5CB8)),
  ],
  icon: Symbols.hourglass_bottom_rounded,
  size: .36,
);

/// A closed book seen from the front, with the edge of its pages below.
PinArt _book() => PinArt(
  Path()..addRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTRB(.13, .04, .87, .96),
      const Radius.circular(.07),
    ),
  ),
  [
    (_all, const Color(0xFF8C3B2A)),
    (
      Path()..addRect(const Rect.fromLTRB(-1, .82, 2, 2)),
      const Color(0xFFFFF1D6),
    ),
    (
      Path()..addRect(const Rect.fromLTRB(-1, -1, .27, 2)),
      const Color(0xFF64261B),
    ),
    (
      _poly(const [
        Offset(.66, .02),
        Offset(.78, .02),
        Offset(.78, .3),
        Offset(.72, .24),
        Offset(.66, .3),
      ]),
      const Color(0xFFE9A03B),
    ),
  ],
  icon: Symbols.auto_stories_rounded,
  at: const Offset(.55, .54),
  size: .32,
);

/// A heart with one side in the light.
PinArt _heart() => PinArt(
  Path()
    ..moveTo(.5, .95)
    ..cubicTo(.16, .7, .03, .5, .03, .32)
    ..cubicTo(.03, .14, .15, .06, .27, .06)
    ..cubicTo(.38, .06, .46, .12, .5, .22)
    ..cubicTo(.54, .12, .62, .06, .73, .06)
    ..cubicTo(.85, .06, .97, .14, .97, .32)
    ..cubicTo(.97, .5, .84, .7, .5, .95)
    ..close(),
  [
    (_all, const Color(0xFFD23F6D)),
    (_disc(const Offset(.2, .22), .4), const Color(0xFFEC6C93)),
  ],
  icon: Symbols.handshake_rounded,
  at: const Offset(.5, .42),
  size: .44,
);

/// Three circles that overlap, for joining in.
PinArt _joined() {
  final discs = [
    for (var i = 0; i < 3; i++)
      _disc(_polar(i * math.pi * 2 / 3, .235, const Offset(.5, .53)), .262),
  ];
  return PinArt(
    discs.reduce((a, b) => Path.combine(PathOperation.union, a, b)),
    [
      (discs[0], const Color(0xFFE8702E)),
      (discs[1], const Color(0xFF2B7FD0)),
      (discs[2], const Color(0xFF2BA46B)),
      (_disc(const Offset(.5, .53), .175), const Color(0xFFFFF1D6)),
    ],
    icon: Symbols.groups_rounded,
    mark: const Color(0xFF6B3310),
    at: const Offset(.5, .53),
    size: .27,
  );
}

/// A speech bubble asking something.
PinArt _speech() => PinArt(
  Path.combine(
    PathOperation.union,
    Path()..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(.04, .08, .96, .76),
        const Radius.circular(.2),
      ),
    ),
    _poly(const [Offset(.2, .66), Offset(.5, .7), Offset(.22, .97)]),
  ),
  [
    (_all, const Color(0xFF1470B8)),
    (_disc(const Offset(.1, -.06), .62), const Color(0xFF3AA0E3)),
  ],
  icon: Symbols.question_mark_rounded,
  at: const Offset(.5, .42),
  size: .48,
);

/// The sun straight overhead, with the score to reach.
PinArt _noon() => PinArt(
  _poly([
    for (var i = 0; i < 24; i++)
      _polar(i * math.pi / 12, i.isEven ? .49 : .375),
  ]),
  [
    (_all, const Color(0xFFD95B1E)),
    (_disc(_centre, .335), const Color(0xFFF28C38)),
    (_disc(_centre, .255), const Color(0xFFFFF1D6)),
  ],
  text: '90',
  mark: const Color(0xFFA83C0C),
  size: .29,
);

/// A cut stone.
PinArt _gem() {
  const girdle = .37;
  const l = Offset(.02, girdle), r = Offset(.98, girdle);
  const a = Offset(.32, girdle), b = Offset(.68, girdle);
  const tl = Offset(.22, .1), tr = Offset(.78, .1), top = Offset(.5, .1);
  const tip = Offset(.5, .95);
  return PinArt(_poly(const [tl, tr, r, tip, l]), [
    (_poly(const [l, a, tip]), const Color(0xFF7A2BB8)),
    (_poly(const [a, b, tip]), const Color(0xFFB45BE8)),
    (_poly(const [b, r, tip]), const Color(0xFF5D1C94)),
    (_poly(const [l, tl, a]), const Color(0xFFCF8BF4)),
    (_poly(const [tl, top, a]), const Color(0xFFE6BFFB)),
    (_poly(const [a, top, b]), const Color(0xFFCF8BF4)),
    (_poly(const [top, tr, b]), const Color(0xFFB45BE8)),
    (_poly(const [tr, r, b]), const Color(0xFF8F3CD0)),
  ]);
}
