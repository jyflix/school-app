import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../motion/motion.dart';
import '../theme/theme.dart';

/// A bar that fills to [value], 0 to 1.
class ProgressLine extends StatelessWidget {
  const ProgressLine(
    this.value, {
    super.key,
    this.color,
    this.height = 8,
    this.label,
  });

  final double value;
  final Color? color;
  final double height;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final fill = color ?? p.accent;
    return Semantics(
      label: label,
      value: '${(value * 100).round()}%',
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0, 1)),
        duration: context.motion(Motion.scene),
        curve: Motion.enter,
        builder: (context, v, _) => CustomPaint(
          size: Size(double.infinity, height),
          painter: _LinePainter(v, fill, p.tint(fill, .16)),
        ),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  const _LinePainter(this.v, this.color, this.track);

  final double v;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(size.height / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, r),
      Paint()..color = track,
    );
    if (v <= 0) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, math.max(size.height, size.width * v), size.height),
        r,
      ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.v != v || old.color != color || old.track != track;
}

/// One share, 0 to 1, shown as how far the sun has risen along its arc.
/// Put a figure in [child]; it sits under the arc.
class SunMeter extends StatelessWidget {
  const SunMeter(
    this.value, {
    super.key,
    this.width = 180,
    this.child,
    this.color,
    this.label,
  });

  final double value;
  final double width;
  final Widget? child;

  /// The filled part of the arc. Defaults to the accent.
  final Color? color;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Semantics(
      label: label,
      value: '${(value * 100).round()}%',
      child: SizedBox(
        width: width,
        height: width * .58,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: value.clamp(0, 1)),
          duration: context.motion(const Duration(milliseconds: 1200)),
          curve: Motion.enter,
          builder: (context, v, child) => CustomPaint(
            painter: _MeterPainter(
              v,
              color ?? p.accent,
              p.wash,
              p.sun,
              p.canvas,
            ),
            child: child,
          ),
          child: Align(alignment: Alignment.bottomCenter, child: child),
        ),
      ),
    );
  }
}

class _MeterPainter extends CustomPainter {
  const _MeterPainter(this.v, this.color, this.track, this.sun, this.paper);

  final double v;
  final Color color;
  final Color track;
  final Color sun;
  final Color paper;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * .055;
    final r = size.width / 2 - stroke * 1.4;
    final center = Offset(size.width / 2, r + stroke * 1.4);
    final rect = Rect.fromCircle(center: center, radius: r);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, math.pi, math.pi, false, pen..color = track);
    if (v > 0) {
      canvas.drawArc(rect, math.pi, math.pi * v, false, pen..color = color);
    }
    final angle = math.pi + math.pi * v;
    final at = center + Offset(math.cos(angle), math.sin(angle)) * r;
    canvas
      ..drawCircle(at, stroke * 1.35, Paint()..color = paper)
      ..drawCircle(at, stroke * 1.05, Paint()..color = sun);
  }

  @override
  bool shouldRepaint(_MeterPainter old) =>
      old.v != v ||
      old.color != color ||
      old.track != track ||
      old.paper != paper;
}
