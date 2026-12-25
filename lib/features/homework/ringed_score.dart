import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import 'pen_moves.dart';

/// A score written at the foot of a page, in the teacher's hand.
TextSpan scoreSpan(TextStyle pen, double? score, int points) => TextSpan(
  // Tall enough for the digits, which reach well above the letters.
  style: pen.copyWith(fontSize: 42, height: 1.3),
  children: [
    // A gap to fill in, the way it is printed on a test.
    TextSpan(text: score == null ? '__' : Fmt.score(score)),
    TextSpan(text: '/$points', style: const TextStyle(fontSize: 27)),
  ],
);

/// How far outside that score its ring runs.
const ringRoom = EdgeInsets.fromLTRB(20, 7, 20, 1);

/// Whether there was nothing more to get. A score like that has a star.
bool isFull(double? score, int points) => score != null && score >= points;

/// A score in the teacher's hand with a ring round it, for lists.
class RingedScore extends StatelessWidget implements Roomy {
  const RingedScore(this.score, this.points, {super.key, this.size = 19});

  final double score;
  final int points;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: RingPainter(context.colors.pen, width: size / 9.5),
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        size * .68,
        size * .32,
        size * .68,
        size * .26,
      ),
      child: Text(
        '${Fmt.score(score)}/$points',
        style: context.type.pen.copyWith(fontSize: size, height: 1.1),
      ),
    ),
  );
}

/// Draws a ring round whatever it is painted over, and a star beside that.
class RingPainter extends CustomPainter {
  const RingPainter(this.color, {required this.width, this.share = 1});

  final Color color;
  final double width;

  /// How much of it has been drawn: the ring from 0 to 1, the star from 1 to 2.
  final double share;

  @override
  void paint(Canvas canvas, Size size) {
    final box = (Offset.zero & size).deflate(width / 2);
    final ink = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final (i, line) in [ringPath(box), starPath(box, width)].indexed) {
      final part = share - i;
      if (part <= 0) return;
      final metric = line.computeMetrics().first;
      canvas.drawPath(
        part >= 1 ? line : metric.extractPath(0, metric.length * part),
        ink,
      );
    }
  }

  @override
  bool shouldRepaint(RingPainter old) =>
      old.share != share || old.color != color || old.width != width;
}
