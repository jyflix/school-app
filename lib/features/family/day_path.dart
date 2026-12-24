import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// One place a child passes on an ordinary day.
typedef PathStop = ({
  IconData icon,
  String label,
  int minute,
  bool done,
  Tone tone,
});

/// The child's day as a path from home and back again. The part already walked
/// is solid, and the sun stands where now is.
class DayPath extends StatelessWidget {
  const DayPath({super.key, required this.stops, required this.now});

  final List<PathStop> stops;

  /// Minutes after midnight.
  final int now;

  static const _height = 74.0;
  static const _radius = 17.0;

  /// Stops passed plus the share of the way to the next one, so 1.5 is halfway
  /// between the second stop and the third.
  double get _position {
    if (now <= stops.first.minute) return 0;
    for (var i = 0; i < stops.length - 1; i++) {
      final from = stops[i].minute, to = stops[i + 1].minute;
      if (now < to) return i + (now - from) / math.max(1, to - from);
    }
    return stops.length - 1;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final fmt = context.fmt;
    return Column(
      children: [
        SizedBox(
          height: _height,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: _position),
            duration: context.motion(const Duration(milliseconds: 1100)),
            curve: Motion.move,
            builder: (context, at, _) => CustomPaint(
              painter: _PathPainter(
                stops: [
                  for (final s in stops)
                    (icon: s.icon, done: s.done, tone: s.tone),
                ],
                at: at,
                p: p,
                font: type.body,
              ),
              size: Size.infinite,
            ),
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final s in stops)
              Expanded(
                child: MergeSemantics(
                  child: Column(
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          s.label,
                          style: type.caption.copyWith(
                            color: p.ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          fmt.bell(s.minute),
                          style: type.caption.copyWith(color: p.inkSoft),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _PathPainter extends CustomPainter {
  const _PathPainter({
    required this.stops,
    required this.at,
    required this.p,
    required this.font,
  });

  final List<({IconData icon, bool done, Tone tone})> stops;
  final double at;
  final Palette p;
  final TextStyle font;

  static const _r = DayPath._radius;

  /// Gentle ground: each stop sits a little higher or lower than the last.
  Offset _place(int i, Size size) {
    final step = size.width / stops.length;
    const lift = [10.0, -7.0, 8.0, -9.0, 6.0];
    return Offset(step * (i + .5), size.height * .5 + lift[i % lift.length]);
  }

  Path _between(Offset a, Offset b) {
    final mid = (a.dx + b.dx) / 2;
    return Path()
      ..moveTo(a.dx, a.dy)
      ..cubicTo(mid, a.dy, mid, b.dy, b.dx, b.dy);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final places = [for (var i = 0; i < stops.length; i++) _place(i, size)];
    final solid = Paint()
      ..color = p.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final dot = Paint()..color = p.ink.withValues(alpha: .26);
    Offset? sun;

    for (var i = 0; i < places.length - 1; i++) {
      final metric = _between(places[i], places[i + 1]).computeMetrics().first;
      // Everything happens between the two circles, never under them.
      const gap = _r + 5;
      final from = gap, to = metric.length - gap;
      final walked = (at - i).clamp(0.0, 1.0);
      final here = from + (to - from) * walked;
      if (walked > 0) {
        canvas.drawPath(metric.extractPath(from, here), solid);
      }
      for (var d = from + 4; d < to; d += 9) {
        if (d < here + 10) continue;
        canvas.drawCircle(metric.getTangentForOffset(d)!.position, 1.7, dot);
      }
      if (at > 0 && i == math.min(at.floor(), places.length - 2)) {
        sun = metric
            .getTangentForOffset(here.clamp(from + 6, to - 6))!
            .position;
      }
    }

    for (final (i, s) in stops.indexed) {
      _stop(canvas, places[i], s, reached: at >= i);
    }
    if (sun != null) {
      canvas
        ..drawCircle(sun, 10.5, Paint()..color = p.canvas)
        ..drawCircle(sun, 7.5, Paint()..color = p.sun);
    }
  }

  void _stop(
    Canvas canvas,
    Offset c,
    ({IconData icon, bool done, Tone tone}) s, {
    required bool reached,
  }) {
    final filled = s.done && reached;
    final fill = switch (s.tone) {
      Tone.good => p.good,
      Tone.warn => p.warn,
      Tone.bad => p.bad,
      _ => p.accent,
    };
    canvas.drawCircle(c, _r, Paint()..color = filled ? fill : p.surface);
    if (!filled) {
      canvas.drawCircle(
        c,
        _r - 1,
        Paint()
          ..color = p.line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    final onFill = fill.computeLuminance() > .34
        ? const Color(0xFF14171F)
        : Colors.white;
    final glyph = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(s.icon.codePoint),
        style: TextStyle(
          inherit: false,
          fontFamily: s.icon.fontFamily,
          package: s.icon.fontPackage,
          fontSize: 20,
          height: 1,
          color: filled ? onFill : p.inkFaint,
          fontVariations: const [FontVariation('FILL', 1)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    glyph
      ..paint(canvas, c - Offset(glyph.width / 2, glyph.height / 2))
      ..dispose();
  }

  @override
  bool shouldRepaint(_PathPainter old) =>
      old.at != at || old.p != p || old.stops != stops;
}
