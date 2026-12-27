import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'sky_colors.dart';

/// The curve the sun follows across a scene.
@immutable
class SunArc {
  const SunArc({
    required this.width,
    required this.top,
    required this.horizon,
    this.inset = 38,
  });

  final double width;

  /// The sun's highest point.
  final double top;

  /// Where it rises and sets.
  final double horizon;

  /// Gap between the ends of the arc and the sides of the scene.
  final double inset;

  double get _rx => width / 2 - inset;
  double get _ry => horizon - top;

  /// Centre of the sun at [t]. Beyond 0 and 1 it keeps sinking.
  Offset at(double t) {
    final angle = math.pi * (1 - t);
    return Offset(
      width / 2 + math.cos(angle) * _rx,
      horizon - math.sin(angle) * _ry,
    );
  }

  /// The [t] for a horizontal finger position.
  double positionFor(double x) {
    final c = ((x - width / 2) / _rx).clamp(-1.0, 1.0);
    return 1 - math.acos(c) / math.pi;
  }

  Path path(double from, double to) {
    const steps = 24;
    final p = Path();
    for (var i = 0; i <= steps; i++) {
      final o = at(from + (to - from) * i / steps);
      i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
    }
    return p;
  }

  @override
  bool operator ==(Object other) =>
      other is SunArc &&
      other.width == width &&
      other.top == top &&
      other.horizon == horizon &&
      other.inset == inset;

  @override
  int get hashCode => Object.hash(width, top, horizon, inset);
}

/// One stretch of the dial drawn along the sun's path, as fractions of the day.
typedef DialSpan = ({double from, double to});

/// Paints a whole scene: sky, sun or moon, stars, clouds, and two hills with a
/// sundial on top. Everything is flat shapes, no gradients.
class SkyPainter extends CustomPainter {
  const SkyPainter({
    required this.t,
    required this.arc,
    required this.hill,
    required this.hillShade,
    this.dark = false,
    this.hillTop,
    this.breath = 0,
    this.drift = .3,
    this.air,
    this.sunRadius = 25,
    this.dial = const [],
    this.dialOpacity = 1,
    this.showSundial = true,
    this.showClouds = true,
    this.showSky = true,
    this.showHills = true,
  }) : super(repaint: air);

  final double t;
  final SunArc arc;
  final Color hill;
  final Color hillShade;
  final bool dark;

  /// Top of the front hill at its centre. Defaults to just under the horizon.
  final double? hillTop;

  /// Where the rings and the clouds are in two slow loops, 0 to 1.
  final double breath;
  final double drift;

  /// Carries both on from there. It repaints the scene and nothing else.
  final Animation<double>? air;

  double get _breath => (breath + (air?.value ?? 0) * 15) % 1;
  double get _drift => (drift + (air?.value ?? 0)) % 1;

  final double sunRadius;
  final List<DialSpan> dial;
  final double dialOpacity;
  final bool showSundial;
  final bool showClouds;

  /// Paint one without the other to put something between them, such as a word
  /// rising from behind the hill.
  final bool showSky;
  final bool showHills;

  /// Ring sizes as a share of the scene.
  static const rings = [.155, .31, .52, .8];

  static double scaleOf(Size size) => math.max(size.width, size.height * .78);

  /// Where the moon is when the sun is at [t].
  static double moonAt(double t) => t > .5 ? (t - 1.02) * 1.6 : 1 + t * 1.6;

  @override
  void paint(Canvas canvas, Size size) {
    final c = SkyColors.at(t, dark: dark);
    final sun = arc.at(t);
    final moon = arc.at(moonAt(t));
    final light = c.night < .5 ? sun : moon;

    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    if (showSky) _sky(canvas, size, c, sun, moon, light);
    if (showHills) _hills(canvas, size, c, light);
    canvas.restore();
  }

  void _sky(
    Canvas canvas,
    Size size,
    SkyColors c,
    Offset sun,
    Offset moon,
    Offset light,
  ) {
    final scale = scaleOf(size);
    canvas.drawColor(c.bands.last, BlendMode.src);
    final fill = Paint()..isAntiAlias = true;
    for (var i = rings.length - 1; i >= 0; i--) {
      final wave = math.sin((_breath + i * .17) * math.pi * 2) * .012;
      canvas.drawCircle(
        light,
        scale * rings[i] * (1 + wave),
        fill..color = c.bands[i],
      );
    }
    if (c.night > 0) _stars(canvas, size, c);
    if (showClouds) _clouds(canvas, size, c);
    if (dial.isNotEmpty && dialOpacity > 0) _dial(canvas, c);
    // The sun is a handle, so nothing drifts in front of it.
    if (c.night < 1) canvas.drawCircle(sun, sunRadius, fill..color = c.sun);
    if (c.night > 0) _moon(canvas, moon, c);
  }

  void _dial(Canvas canvas, SkyColors c) {
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final span in dial) {
      const gap = .007;
      final from = span.from + gap;
      final to = span.to - gap;
      if (to <= from) continue;
      final current = t >= span.from && t < span.to;
      canvas.drawPath(
        arc.path(from, to),
        stroke
          ..strokeWidth = current ? 5 : 3
          ..color = c.ink.withValues(alpha: (current ? .5 : .2) * dialOpacity),
      );
      final done = math.min(t, to);
      if (done > from) {
        canvas.drawPath(
          arc.path(from, done),
          stroke..color = c.ink.withValues(alpha: .72 * dialOpacity),
        );
      }
    }
  }

  void _stars(Canvas canvas, Size size, SkyColors c) {
    final paint = Paint();
    for (var i = 0; i < 34; i++) {
      // Fixed, evenly scattered positions.
      final x = (i * .618034 + .13) % 1 * size.width;
      final y = (i * .754877 + .07) % 1 * arc.horizon * .96;
      final twinkle =
          .55 + .45 * math.sin((_breath * 2 + i * .21) * math.pi * 2);
      paint.color = Colors.white.withValues(alpha: c.night * twinkle * .85);
      canvas.drawCircle(Offset(x, y), i % 5 == 0 ? 1.7 : 1.05, paint);
    }
  }

  void _moon(Canvas canvas, Offset at, SkyColors c) {
    final r = sunRadius * .92;
    final paint = Paint()
      ..color = const Color(0xFFF6F1DC).withValues(alpha: c.night);
    canvas.drawCircle(at, r, paint);
    paint.color = const Color(0xFFDCD5B8).withValues(alpha: c.night);
    canvas
      ..drawCircle(at + Offset(-r * .32, -r * .2), r * .22, paint)
      ..drawCircle(at + Offset(r * .3, r * .1), r * .15, paint)
      ..drawCircle(at + Offset(-r * .08, r * .44), r * .12, paint);
  }

  void _clouds(Canvas canvas, Size size, SkyColors c) {
    final paint = Paint()..color = c.cloud.withValues(alpha: dark ? .55 : .9);
    final height = arc.horizon - arc.top;
    // x offset, height in the sky, size, speed
    const clouds = [
      (.06, .2, 1.0, 1.0),
      (.62, .5, .78, 1.0),
      (.98, .06, .6, 1.0),
    ];
    for (final (x, y, s, speed) in clouds) {
      final span = size.width + 160;
      final dx = ((x + _drift * speed) % 1) * span - 80;
      _cloud(canvas, Offset(dx, arc.top + height * y), s * 1.05, paint);
    }
  }

  void _cloud(Canvas canvas, Offset o, double s, Paint paint) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(-34 * s, -9 * s, 72 * s, 18 * s),
          Radius.circular(9 * s),
        ),
      )
      ..addOval(
        Rect.fromCircle(center: Offset(-9 * s, -10 * s), radius: 13 * s),
      )
      ..addOval(
        Rect.fromCircle(center: Offset(12 * s, -8 * s), radius: 10 * s),
      );
    canvas.drawPath(path.shift(o), paint);
  }

  static double _sag(double width) => math.min(34.0, width * .07);

  /// The front hill of a scene, whose crest is at [top].
  static Path frontHill(Size size, double top) {
    final w = size.width, sag = _sag(w);
    return Path()
      ..moveTo(0, top + sag)
      ..quadraticBezierTo(w / 2, top - sag, w, top + sag)
      ..lineTo(w, size.height)
      ..lineTo(0, size.height)
      ..close();
  }

  /// How far below its crest the front hill begins at [x].
  static double hillEdge(double width, double x) {
    final t = x / width;
    return _sag(width) * (1 - 4 * t * (1 - t));
  }

  void _hills(Canvas canvas, Size size, SkyColors c, Offset light) {
    final w = size.width;
    final top = hillTop ?? arc.horizon - 4;
    final back = Path()
      ..moveTo(0, top + 6)
      ..cubicTo(w * .16, top - 30, w * .3, top - 34, w * .46, top - 6)
      ..cubicTo(w * .62, top - 30, w * .82, top - 46, w, top - 14)
      ..lineTo(w, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(back, Paint()..color = Color.lerp(hill, c.bands[3], .5)!);

    final front = frontHill(size, top);
    canvas.drawPath(front, Paint()..color = hill);
    if (!showSundial) return;

    // The sundial: a fin whose shadow falls away from the light.
    final foot = Offset(w / 2, top + 3);
    final lean = ((light.dx - foot.dx) / (w / 2)).clamp(-1.0, 1.0);
    final height = ((arc.horizon - light.dy) / (arc.horizon - arc.top)).clamp(
      0.0,
      1.0,
    );
    final tip = Offset(
      foot.dx - lean * w * .66,
      foot.dy + 20 + height * 34 + (size.height - foot.dy) * .12,
    );
    canvas
      ..save()
      ..clipPath(front)
      ..drawPath(
        Path()
          ..moveTo(foot.dx - 15, foot.dy)
          ..lineTo(foot.dx + 15, foot.dy)
          ..lineTo(tip.dx, tip.dy)
          ..close(),
        Paint()..color = hillShade,
      )
      ..restore()
      ..drawPath(
        Path()
          ..moveTo(foot.dx - 15, foot.dy + 1)
          ..lineTo(foot.dx + 15, foot.dy + 1)
          ..lineTo(foot.dx + 15, foot.dy - 25)
          ..close(),
        Paint()..color = Colors.white,
      );
  }

  @override
  bool shouldRepaint(SkyPainter old) =>
      old.t != t ||
      old.arc != arc ||
      old.hill != hill ||
      old.dark != dark ||
      old.hillTop != hillTop ||
      old.breath != breath ||
      old.drift != drift ||
      old.air != air ||
      old.dialOpacity != dialOpacity ||
      old.dial != dial ||
      old.sunRadius != sunRadius ||
      old.showClouds != showClouds;
}
