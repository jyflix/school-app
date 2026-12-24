import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import 'pin_art.dart';

/// A badge drawn as an enamel pin. An earned one is solid metal and enamel and
/// catches the light; one still being earned is an outline that fills up.
class Pin extends StatelessWidget {
  const Pin(
    this.badgeId, {
    super.key,
    required this.size,
    this.progress = 1,
    this.tilt,
    this.sweep,
    this.onFelt = false,
  });

  final String badgeId;
  final double size;

  /// From 0 to 1. At 1 it is earned.
  final double progress;

  /// How it is being held. Null lies flat.
  final Tilt? tilt;

  /// Runs from 0 to 1 while a light passes over it.
  final Animation<double>? sweep;

  /// Draws an unfinished pin in white, for the coloured background.
  final bool onFelt;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final art = PinArt.of(badgeId);
    if (progress < 1) {
      return TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: progress),
        duration: context.motion(Motion.scene * 1.4),
        curve: Motion.enter,
        builder: (context, level, _) => CustomPaint(
          size: Size.square(size),
          painter: _MouldPainter(
            art,
            level: level,
            edge: onFelt ? Colors.white : p.inkFaint,
            empty: onFelt ? p.hillShade : p.ink.withValues(alpha: .05),
          ),
        ),
      );
    }
    final tilt = this.tilt;
    return RepaintBoundary(
      child: ListenableBuilder(
        listenable: Listenable.merge([tilt, sweep]),
        builder: (context, _) {
          final at = tilt?.value ?? Offset.zero;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, .16 / size)
              ..rotateX(-at.dy * .5)
              ..rotateY(at.dx * .5),
            child: CustomPaint(
              size: Size.square(size),
              painter: _PinPainter(art, tilt: at, sweep: sweep?.value ?? 1),
            ),
          );
        },
      ),
    );
  }
}

/// How far a held pin leans, from -1 to 1 each way. It follows [target] on a
/// spring, so it swings into place and swings back when let go.
class Tilt extends ValueNotifier<Offset> {
  Tilt(TickerProvider vsync) : super(Offset.zero) {
    _ticker = vsync.createTicker(_tick);
  }

  late final Ticker _ticker;
  Offset _speed = Offset.zero;
  Offset _target = Offset.zero;
  Duration _last = Duration.zero;

  /// Leans towards [to]. With [still] it goes there at once.
  void lean(Offset to, {bool still = false}) {
    _target = Offset(to.dx.clamp(-1, 1), to.dy.clamp(-1, 1));
    if (still) {
      _ticker.stop();
      _speed = Offset.zero;
      value = _target;
    } else {
      _wake();
    }
  }

  /// Sets it swinging, like something just picked up.
  void nudge(Offset speed) {
    _speed += speed;
    _wake();
  }

  void _wake() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration elapsed) {
    var left = math.min((elapsed - _last).inMicroseconds / 1e6, .05);
    _last = elapsed;
    // Small fixed steps keep the spring steady when frames are dropped.
    var at = value;
    while (left > 0) {
      final dt = math.min(left, 1 / 240);
      _speed += ((_target - at) * 190 - _speed * 13) * dt;
      at += _speed * dt;
      left -= dt;
    }
    if ((at - _target).distance < .001 && _speed.distance < .01) {
      at = _target;
      _speed = Offset.zero;
      _ticker.stop();
    }
    value = at;
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

const _metal = Color(0xFFD9B06A);
const _metalEdge = Color(0xFF94692B);
const _metalLight = Color(0xFFF7E3B8);

class _PinPainter extends CustomPainter {
  const _PinPainter(this.art, {required this.tilt, required this.sweep});

  final PinArt art;
  final Offset tilt;
  final double sweep;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width * .94;
    canvas.translate(size.width * .03, size.width * .02);
    final outline = _scaled(art.outline, s);
    final rim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = s * .062;

    // The thickness of the metal shows on the side that leans away.
    final side = outline.shift(
      Offset(-tilt.dx * s * .045, s * .032 + tilt.dy * s * .035),
    );
    canvas
      ..drawPath(side, Paint()..color = _metalEdge)
      ..drawPath(side, rim..color = _metalEdge)
      ..save()
      ..clipPath(outline);
    _enamel(canvas, art, s);
    canvas.restore();

    canvas.drawPath(outline, rim..color = _metal);

    // The light: a wide band and a thin one, across enamel and metal alike.
    final rest = .06 + (tilt.dx - tilt.dy) * .42;
    final passing = sweep <= 0 || sweep >= 1
        ? rest
        : ui.lerpDouble(-.55, 1.6, Curves.easeInOut.transform(sweep))!;
    final light = Path()
      ..addPath(_band(passing, .24, s), Offset.zero)
      ..addPath(_band(passing + .32, .07, s), Offset.zero);
    canvas
      ..save()
      ..clipPath(outline)
      ..drawPath(light, Paint()..color = Colors.white.withValues(alpha: .34))
      ..restore()
      ..save()
      ..clipPath(light)
      ..drawPath(outline, rim..color = _metalLight)
      ..restore();
  }

  /// A slanted strip of light, [at] along the pin from 0 to 1.
  static Path _band(double at, double wide, double s) => Path()
    ..moveTo((at + .22) * s, -.1 * s)
    ..lineTo((at + .22 + wide) * s, -.1 * s)
    ..lineTo((at - .22 + wide) * s, 1.1 * s)
    ..lineTo((at - .22) * s, 1.1 * s)
    ..close();

  @override
  bool shouldRepaint(_PinPainter old) =>
      old.art != art || old.tilt != tilt || old.sweep != sweep;
}

/// A pin still being made: the outline, filled from the bottom as far as the
/// student has got.
class _MouldPainter extends CustomPainter {
  const _MouldPainter(
    this.art, {
    required this.level,
    required this.edge,
    required this.empty,
  });

  final PinArt art;
  final double level;
  final Color edge;
  final Color empty;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width * .94;
    canvas.translate(size.width * .03, size.width * .03);
    final outline = _scaled(art.outline, s);
    final box = outline.getBounds();
    final top = ui.lerpDouble(box.bottom, box.top, level)!;
    canvas
      ..drawPath(outline, Paint()..color = empty)
      ..save()
      ..clipPath(outline)
      ..clipRect(Rect.fromLTRB(box.left, top, box.right, box.bottom));
    if (level > 0) _enamel(canvas, art, s);
    canvas
      ..restore()
      ..drawPath(
        outline,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = math.max(1.6, s * .022)
          ..color = edge,
      );
  }

  @override
  bool shouldRepaint(_MouldPainter old) =>
      old.art != art ||
      old.level != level ||
      old.edge != edge ||
      old.empty != empty;
}

Path _scaled(Path unit, double s) =>
    unit.transform(Matrix4.diagonal3Values(s, s, 1).storage);

/// The coloured fields with metal between them, and the mark on top.
void _enamel(Canvas canvas, PinArt art, double s) {
  final wire = Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = s * .021
    ..color = _metal;
  for (final (field, color) in art.fields) {
    final path = _scaled(field, s);
    canvas
      ..drawPath(path, Paint()..color = color)
      ..drawPath(path, wire);
  }
  final icon = art.icon;
  final text =
      art.text ?? (icon == null ? null : String.fromCharCode(icon.codePoint));
  if (text == null) return;
  final mark = TextPainter(
    textDirection: TextDirection.ltr,
    text: TextSpan(
      text: text,
      style: icon == null
          ? TextStyle(
              fontFamily: AppType.headFont,
              fontWeight: FontWeight.w800,
              fontSize: art.size * s,
              height: 1,
              letterSpacing: -.01 * s,
              color: art.mark,
            )
          : TextStyle(
              fontFamily: icon.fontFamily,
              package: icon.fontPackage,
              fontSize: art.size * s,
              height: 1,
              color: art.mark,
              fontVariations: const [
                FontVariation('FILL', 1),
                FontVariation('wght', 600),
              ],
            ),
    ),
  )..layout();
  mark
    ..paint(canvas, art.at * s - mark.size.center(Offset.zero))
    ..dispose();
}
