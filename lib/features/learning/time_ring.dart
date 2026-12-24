import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// The question's number inside a ring that empties as the time runs out, with
/// the seconds left underneath.
class TimeRing extends StatelessWidget {
  const TimeRing({
    super.key,
    required this.number,
    required this.seconds,
    required this.time,
    required this.running,
    this.size = 108,
  });

  final int number;
  final int seconds;

  /// How much of the time has gone, 0 to 1.
  final Animation<double> time;
  final bool running;
  final double size;

  /// From here on the ring says there is not long left.
  static const hurry = 5;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final calm = context.calm;
    return TweenAnimationBuilder<double>(
      // Winds up to full as each question arrives.
      key: ValueKey(number),
      tween: Tween(begin: 0, end: 1),
      duration: context.motion(Motion.scene),
      curve: Motion.enter,
      builder: (context, wound, _) => AnimatedBuilder(
        animation: time,
        builder: (context, _) {
          final left = (1 - time.value) * seconds;
          final whole = left.ceil();
          final short = whole <= hurry;
          final color = short ? p.badText : p.accent;
          // One small beat per second at the end.
          final beat = running && short && !calm && whole > 0
              ? math.exp(-(1 - (left - left.floor())) * 7) * .07
              : 0.0;
          return Semantics(
            label: 'Question $number',
            value: '$whole seconds left',
            excludeSemantics: true,
            child: Column(
              children: [
                Transform.scale(
                  scale: 1 + beat,
                  child: CustomPaint(
                    painter: _RingPainter(
                      share: math.min(
                        wound,
                        calm ? whole / seconds : left / seconds,
                      ),
                      color: color,
                      track: p.tint(color, .15),
                    ),
                    child: SizedBox.square(
                      dimension: size,
                      child: Center(
                        child: Text(
                          '$number',
                          textScaler: TextScaler.noScaling,
                          style: context.type.figure.copyWith(
                            fontSize: size * .42,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      whole == 0
                          ? Symbols.timer_off_rounded
                          : running
                          ? Symbols.timer_rounded
                          : Symbols.pause_circle_rounded,
                      size: 18,
                      fill: 1,
                      color: short ? p.badText : p.inkSoft,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '$whole s',
                      style: context.type.number.copyWith(
                        fontSize: 16,
                        color: short ? p.badText : p.inkSoft,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.share,
    required this.color,
    required this.track,
  });

  final double share;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.shortestSide * .085;
    final rect = (Offset.zero & size).deflate(width / 2);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, pen..color = track);
    if (share <= 0) return;
    // Empties clockwise, the way a clock hand sweeps.
    final gone = math.pi * 2 * (1 - share);
    canvas.drawArc(
      rect,
      -math.pi / 2 + gone,
      math.pi * 2 - gone,
      false,
      pen..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.share != share || old.color != color || old.track != track;
}
