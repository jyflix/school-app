import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// What a mood looks like as weather. Every part is a number, so one kind of
/// weather can clear up, or close in, to become another.
@immutable
class WeatherLook {
  const WeatherLook({
    required this.sky,
    required this.cloud,
    required this.cloudShade,
    this.sun = 0,
    this.clouds = 0,
    this.rain = 0,
    this.storm = 0,
  });

  /// Rings of sky around the sun, from the innermost out. The last fills the
  /// rest.
  final List<Color> sky;
  final Color cloud;
  final Color cloudShade;

  /// How high the sun is, from 0 behind the hill to 1.
  final double sun;

  /// How much of the sky is covered, how hard it rains, and whether it is a
  /// storm, each 0 to 1.
  final double clouds;
  final double rain;
  final double storm;

  static List<Color> _bands(double t, bool dark) =>
      SkyColors.at(t, dark: dark).bands;

  /// The weather for a mood from 1 to 5. Null is the sky before sunrise, for a
  /// day that has not been described yet.
  static WeatherLook of(int? level, {required bool dark}) => switch (level) {
    1 => WeatherLook(
      sky: dark
          ? const [
              Color(0xFF3A4063),
              Color(0xFF2D3352),
              Color(0xFF232843),
              Color(0xFF1A1F36),
              Color(0xFF13172A),
            ]
          : const [
              Color(0xFF7780A4),
              Color(0xFF5E688E),
              Color(0xFF4A5479),
              Color(0xFF394264),
              Color(0xFF2B3252),
            ],
      cloud: dark ? const Color(0xFF4A5275) : const Color(0xFF727B9D),
      cloudShade: dark ? const Color(0xFF333A59) : const Color(0xFF4F587C),
      clouds: 1,
      rain: 1,
      storm: 1,
    ),
    2 => WeatherLook(
      sky: dark
          ? const [
              Color(0xFF3F4C64),
              Color(0xFF334056),
              Color(0xFF2A354A),
              Color(0xFF212B3E),
              Color(0xFF1A2233),
            ]
          : const [
              Color(0xFFA9B9D1),
              Color(0xFF93A6C2),
              Color(0xFF7D91B0),
              Color(0xFF697D9D),
              Color(0xFF586C8C),
            ],
      cloud: dark ? const Color(0xFF5D6A83) : const Color(0xFFD0D9E6),
      cloudShade: dark ? const Color(0xFF465269) : const Color(0xFFA3B1C6),
      clouds: 1,
      rain: .62,
    ),
    3 => WeatherLook(
      sky: dark
          ? const [
              Color(0xFF545F74),
              Color(0xFF465064),
              Color(0xFF3A4355),
              Color(0xFF2F3747),
              Color(0xFF262D3B),
            ]
          : const [
              Color(0xFFF0F3F8),
              Color(0xFFDCE4EE),
              Color(0xFFC7D2E1),
              Color(0xFFB2C0D4),
              Color(0xFF9FB0C8),
            ],
      cloud: dark ? const Color(0xFF7D889C) : const Color(0xFFFBFCFE),
      cloudShade: dark ? const Color(0xFF606B80) : const Color(0xFFDDE4EE),
      sun: .5,
      clouds: 1,
    ),
    4 => WeatherLook(
      sky: _bands(.2, dark),
      cloud: dark ? const Color(0xFF9DB6CC) : Colors.white,
      cloudShade: dark ? const Color(0xFF7994AE) : const Color(0xFFE1F0FB),
      sun: .84,
      clouds: .55,
    ),
    5 => WeatherLook(
      sky: _bands(.5, dark),
      cloud: dark ? const Color(0xFF9DB6CC) : Colors.white,
      cloudShade: dark ? const Color(0xFF7994AE) : const Color(0xFFE1F0FB),
      sun: 1,
      clouds: .12,
    ),
    _ => WeatherLook(
      sky: _bands(-.02, dark),
      cloud: dark ? const Color(0xFF6A4B66) : const Color(0xFFFFE3D6),
      cloudShade: dark ? const Color(0xFF553C55) : const Color(0xFFF0CFD2),
      sun: .1,
      clouds: .3,
    ),
  };

  static WeatherLook lerp(WeatherLook a, WeatherLook b, double t) {
    double mix(double x, double y) => x + (y - x) * t;
    return WeatherLook(
      sky: [
        for (var i = 0; i < a.sky.length; i++)
          Color.lerp(a.sky[i], b.sky[i], t.clamp(0, 1))!,
      ],
      cloud: Color.lerp(a.cloud, b.cloud, t.clamp(0, 1))!,
      cloudShade: Color.lerp(a.cloudShade, b.cloudShade, t.clamp(0, 1))!,
      sun: mix(a.sun, b.sun),
      clouds: mix(a.clouds, b.clouds),
      rain: mix(a.rain, b.rain),
      storm: mix(a.storm, b.storm),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is WeatherLook &&
      other.sky.last == sky.last &&
      other.cloud == cloud &&
      other.sun == sun &&
      other.clouds == clouds &&
      other.rain == rain &&
      other.storm == storm;

  @override
  int get hashCode => Object.hash(sky.last, cloud, sun, clouds, rain, storm);
}

class _LookTween extends Tween<WeatherLook> {
  _LookTween(WeatherLook end) : super(end: end);

  @override
  WeatherLook lerp(double t) => WeatherLook.lerp(begin!, end!, t);
}

/// A moving picture of the weather over the app's hill. Changing [level] lets
/// the old weather clear while the new one comes in.
class WeatherScene extends StatelessWidget {
  const WeatherScene({
    super.key,
    required this.level,
    required this.height,
    required this.hillShare,
    required this.child,
  });

  /// 1 to 5, or null before anything is picked.
  final int? level;
  final double height;

  /// How much of the height the hill takes, for [child] to stand on.
  final double hillShare;
  final Widget child;

  /// The still picture: a moment with lightning in it, if there is a storm.
  static const _still = .271;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return ClipRRect(
      borderRadius: BorderRadius.circular(Corners.panel),
      child: SizedBox(
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ExcludeSemantics(
              child: TweenAnimationBuilder<WeatherLook>(
                tween: _LookTween(WeatherLook.of(level, dark: p.isDark)),
                duration: context.motion(const Duration(milliseconds: 1500)),
                curve: Motion.move,
                builder: (context, look, _) => Loop.paint(
                  period: const Duration(seconds: 60),
                  rest: _still,
                  size: Size.infinite,
                  painter: (minute) => WeatherPainter(
                    look: look,
                    minute: minute,
                    hill: p.hill,
                    hillShade: p.hillShade,
                    hillShare: hillShare,
                  ),
                ),
              ),
            ),
            Align(alignment: AlignmentDirectional.bottomStart, child: child),
          ],
        ),
      ),
    );
  }
}

/// Paints [look] as it moves through a [minute] that runs from 0 to 1 and joins
/// up with itself.
class WeatherPainter extends CustomPainter {
  const WeatherPainter({
    required this.look,
    required this.minute,
    required this.hill,
    required this.hillShade,
    required this.hillShare,
  }) : super(repaint: minute);

  final WeatherLook look;
  final Animation<double> minute;
  double get t => minute.value;
  final Color hill;
  final Color hillShade;
  final double hillShare;

  static const _sun = Color(0xFFFFC93C);

  /// Where each cloud starts, how high it hangs, its size, and how many times
  /// it crosses the sky in a minute.
  static const _clouds = [
    (x: .16, y: .3, size: 1.25, speed: 1),
    (x: .72, y: .17, size: 1.0, speed: 1),
    (x: .46, y: .42, size: 1.5, speed: 2),
    (x: .94, y: .36, size: 1.3, speed: 1),
    (x: .3, y: .1, size: 1.35, speed: 1),
    (x: .6, y: .06, size: 1.6, speed: 1),
  ];

  /// When lightning strikes, and for how long, as shares of the minute.
  static const _strikes = [.04, .13, .27, .41, .5, .62, .77, .9];
  static const _strikeLength = .006;

  @override
  void paint(Canvas canvas, Size size) {
    final ground = size.height * (1 - hillShare);
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    _sky(canvas, size, ground);
    if (look.storm > 0) _lightning(canvas, size, ground);
    _cloudLayer(canvas, size, ground);
    if (look.rain > 0) _rain(canvas, size, ground);
    _hills(canvas, size, ground);
    canvas.restore();
  }

  Offset _sunAt(Size size, double ground) =>
      Offset(size.width * .7, ground + 34 - (ground * .74 + 34) * look.sun);

  void _sky(Canvas canvas, Size size, double ground) {
    final fill = Paint();
    final sun = _sunAt(size, ground);
    canvas.drawRect(Offset.zero & size, fill..color = look.sky.last);
    final scale = SkyPainter.scaleOf(size);
    for (var i = SkyPainter.rings.length - 1; i >= 0; i--) {
      final breath = math.sin((t * 12 + i * .17) * math.pi * 2) * .014;
      canvas.drawCircle(
        sun,
        scale * SkyPainter.rings[i] * (1 + breath),
        fill..color = look.sky[i],
      );
    }
    canvas.drawCircle(sun, 30, fill..color = _sun);
  }

  void _cloudLayer(Canvas canvas, Size size, double ground) {
    final shown = look.clouds * _clouds.length;
    for (final (i, c) in _clouds.indexed) {
      // They arrive one after another, each growing out of nothing.
      final grown = (shown - i).clamp(0.0, 1.0);
      if (grown == 0) continue;
      final span = size.width + 200;
      final x = ((c.x + t * c.speed) % 1) * span - 100;
      final y = ground * c.y + 14;
      final s = c.size * Motion.pop.transform(grown);
      final path = _cloud(Offset(x, y), s);
      canvas
        ..save()
        ..clipPath(path)
        ..drawPaint(Paint()..color = look.cloudShade)
        ..drawPath(
          _cloud(Offset(x - 4 * s, y - 7 * s), s),
          Paint()..color = look.cloud,
        )
        ..restore();
    }
  }

  static Path _cloud(Offset o, double s) =>
      (Path()
            ..addRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(-40 * s, -11 * s, 84 * s, 22 * s),
                Radius.circular(11 * s),
              ),
            )
            ..addOval(
              Rect.fromCircle(center: Offset(-10 * s, -12 * s), radius: 16 * s),
            )
            ..addOval(
              Rect.fromCircle(center: Offset(14 * s, -9 * s), radius: 12 * s),
            ))
          .shift(o);

  void _rain(Canvas canvas, Size size, double ground) {
    const most = 54;
    final count = look.rain * most;
    final wind = look.storm * .34;
    final pen = Paint()
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final top = ground * .24;
    for (var i = 0; i < most; i++) {
      final strength = (count - i).clamp(0.0, 1.0);
      if (strength == 0) break;
      // Evenly scattered, and each drop falls a whole number of times a minute.
      final x0 = (i * .618034 + .11) % 1;
      final fall = (i * .754877 + t * (54 + i % 4 * 6)) % 1;
      final floor = _groundAt(x0, size, ground) + 6;
      final y = top + (floor - top) * fall;
      final x = x0 * (size.width + 80) - 20 - (y - top) * wind;
      final length = 11 + i % 3 * 3 + look.storm * 5;
      pen.color = Colors.white.withValues(
        alpha: .62 * strength * (fall * 7).clamp(0, 1),
      );
      canvas.drawLine(Offset(x, y), Offset(x + length * wind, y - length), pen);
    }
  }

  /// The top of the front hill at [share] of the width.
  double _groundAt(double share, Size size, double ground) {
    final sag = math.min(26.0, size.width * .06);
    final u = share * 2 - 1;
    return ground + sag * u * u;
  }

  void _lightning(Canvas canvas, Size size, double ground) {
    for (final (i, start) in _strikes.indexed) {
      final age = (t - start) / _strikeLength;
      if (age < 0 || age > 1) continue;
      final x = size.width * const [.3, .74, .56, .22, .82, .4, .66, .14][i];
      final top = ground * .3;
      final h = ground * .78 - top;
      // A single fade, never a flicker.
      final paint = Paint()
        ..color = const Color(0xFFFFF6D2)
            .withValues(alpha: look.storm * (1 - age * age));
      canvas.drawPath(
        Path()
          ..moveTo(x + 9, top)
          ..lineTo(x - 13, top + h * .52)
          ..lineTo(x - 1, top + h * .52)
          ..lineTo(x - 12, top + h)
          ..lineTo(x + 17, top + h * .4)
          ..lineTo(x + 4, top + h * .4)
          ..lineTo(x + 20, top)
          ..close(),
        paint,
      );
    }
  }

  void _hills(Canvas canvas, Size size, double ground) {
    final w = size.width;
    final back = Path()
      ..moveTo(0, ground + 8)
      ..cubicTo(w * .16, ground - 26, w * .3, ground - 30, w * .46, ground - 4)
      ..cubicTo(w * .62, ground - 24, w * .82, ground - 38, w, ground - 10)
      ..lineTo(w, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(back, Paint()..color = Color.lerp(hill, look.sky[3], .5)!);
    final edge = _groundAt(0, size, ground);
    final front = Path()
      ..moveTo(0, edge)
      ..quadraticBezierTo(w / 2, ground * 2 - edge, w, edge)
      ..lineTo(w, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(front, Paint()..color = hill);

    // The sundial only throws a shadow when the sun is out.
    final foot = Offset(w * .26, _groundAt(.26, size, ground) + 5);
    final light = ((look.sun - .5) * 2).clamp(0.0, 1.0);
    if (light > 0) {
      canvas.drawPath(
        Path()
          ..moveTo(foot.dx - 10, foot.dy)
          ..lineTo(foot.dx + 10, foot.dy)
          ..lineTo(foot.dx - 44, foot.dy + 26)
          ..close(),
        Paint()..color = hillShade.withValues(alpha: light),
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(foot.dx - 10, foot.dy + 1)
        ..lineTo(foot.dx + 10, foot.dy + 1)
        ..lineTo(foot.dx + 10, foot.dy - 17)
        ..close(),
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(WeatherPainter old) =>
      old.look != look || old.hill != hill;
}

/// One day's weather as a small round picture, for a month of them together.
class WeatherDot extends StatelessWidget {
  const WeatherDot(this.level, {super.key, this.size = 34});

  final int level;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _DotPainter(
      level,
      WeatherLook.of(level, dark: context.colors.isDark),
    ),
  );
}

class _DotPainter extends CustomPainter {
  const _DotPainter(this.level, this.look);

  final int level;
  final WeatherLook look;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final fill = Paint();
    canvas
      ..save()
      ..clipPath(Path()..addOval(Offset.zero & size))
      ..scale(s / 40)
      ..drawPaint(fill..color = look.sky[level == 5 ? 3 : 2]);
    void sun(Offset at, double r) => canvas
      ..drawCircle(at, r * 1.75, fill..color = look.sky[level == 3 ? 1 : 0])
      ..drawCircle(at, r, fill..color = WeatherPainter._sun);
    void cloud(Offset at, double size, Color color) =>
        canvas.drawPath(WeatherPainter._cloud(at, size), fill..color = color);
    void drops(List<Offset> at, double slant) {
      final pen = Paint()
        ..color = Colors.white.withValues(alpha: .9)
        ..strokeWidth = 2.3
        ..strokeCap = StrokeCap.round;
      for (final o in at) {
        canvas.drawLine(o, o + Offset(-slant, 5), pen);
      }
    }

    switch (level) {
      case 5:
        sun(const Offset(20, 20), 9);
      case 4:
        sun(const Offset(25, 15), 7.5);
        cloud(const Offset(18, 28), .34, look.cloud);
      case 3:
        cloud(const Offset(25, 17), .32, look.cloudShade);
        cloud(const Offset(18, 26), .38, look.cloud);
      case 2:
        cloud(const Offset(20, 19), .4, look.cloud);
        drops(const [Offset(13, 27), Offset(20, 28), Offset(27, 27)], 0);
      default:
        cloud(const Offset(20, 17), .42, look.cloud);
        canvas.drawPath(
          Path()
            ..moveTo(22, 19)
            ..lineTo(14, 28)
            ..lineTo(19, 28)
            ..lineTo(16, 36)
            ..lineTo(26, 25)
            ..lineTo(21, 25)
            ..lineTo(25, 19)
            ..close(),
          fill..color = const Color(0xFFFFF0B8),
        );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DotPainter old) => old.level != level || old.look != look;
}
