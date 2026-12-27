import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'crowd_plan.dart';

/// What the app is named after, on top of the first hill for as long as it is
/// night: a fin whose shadow goes round as the moon does. At dawn it sinks into
/// the hill, to make room for people.
///
/// The fin is behind the hill and the shadow lies on it, so each is painted by
/// itself.
class SundialPainter extends CustomPainter {
  SundialPainter({
    required Listenable repaint,
    required this.hill,
    required this.moon,
    required this.up,
    this.shadow,
  }) : super(repaint: repaint);

  final Hill hill;
  final Offset Function() moon;

  /// How much of it is still there, from 1 down to 0.
  final double Function() up;

  /// The colour of the shadow, or null to paint the fin.
  final Color? shadow;

  static const _half = 17.0;
  static const _high = 30.0;

  @override
  void paint(Canvas canvas, Size size) {
    final up = this.up();
    if (up <= 0) return;
    final x = size.width / 2;
    final foot = Offset(x, hill.at(x) + 3);
    final shadow = this.shadow;
    if (shadow == null) {
      final at = foot + Offset(0, (1 - up) * (_high + 8));
      canvas.drawPath(
        Path()
          ..moveTo(at.dx - _half, at.dy)
          ..lineTo(at.dx + _half, at.dy)
          ..lineTo(at.dx + _half, at.dy - _high)
          ..close(),
        Paint()..color = Colors.white,
      );
      return;
    }
    final moon = this.moon();
    final lean = ((moon.dx - foot.dx) / x).clamp(-1.0, 1.0);
    final high = ((foot.dy - moon.dy) / foot.dy).clamp(0.0, 1.0);
    canvas
      ..save()
      ..clipPath(hill.path(size.height))
      ..drawPath(
        Path()
          ..moveTo(foot.dx - _half, foot.dy)
          ..lineTo(foot.dx + _half, foot.dy)
          ..lineTo(
            foot.dx - lean * math.min(size.width * .6, 420),
            foot.dy + 40 + high * 60,
          )
          ..close(),
        Paint()..color = shadow.withValues(alpha: shadow.a * up),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(SundialPainter old) =>
      old.hill != hill || old.shadow != shadow;
}
