import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'paper_look.dart';

/// A small pile of paper, as high as there are sheets in it, up to six.
class PaperPile extends StatelessWidget {
  const PaperPile(
    this.count, {
    super.key,
    this.size = 44,
    this.turned = false,
  });

  final int count;
  final double size;

  /// Face down, the way finished work is put aside.
  final bool turned;


  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: PilePainter(
      count: count,
      look: PaperLook.of(context),
      turned: turned,
    ),
  );
}

/// Where a sheet lies in a pile, so that no two line up and none move about.
({double angle, Offset shift}) lieOf(int index) {
  final turn = ((index * 7 + 3) % 11) / 11 - .5;
  final slip = ((index * 5 + 1) % 7) / 7 - .5;
  return (angle: turn * .2, shift: Offset(slip * .1, turn * .05));
}

class PilePainter extends CustomPainter {
  const PilePainter({
    required this.count,
    required this.look,
    this.turned = false,
  });

  final int count;
  final PaperLook look;
  final bool turned;

  /// Paper is a little taller than it is wide.
  static const shape = 1.28;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height * .8;
    final w = h / shape;
    final sheets = math.min(count, 6);
    final edge = Paint()
      ..color = look.edge
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, size.height * .022);
    for (var i = 0; i < sheets; i++) {
      final lie = lieOf(count - sheets + i);
      // Each sheet sits a hair higher than the one under it.
      final rise = (i - (sheets - 1) / 2) * size.height * .03;
      canvas
        ..save()
        ..translate(
          size.width / 2 + lie.shift.dx * w,
          size.height / 2 - rise + lie.shift.dy * h,
        )
        ..rotate(lie.angle);
      final sheet = Rect.fromCenter(center: Offset.zero, width: w, height: h);
      canvas.drawRect(
        sheet,
        Paint()..color = turned ? look.back : look.face,
      );
      if (!turned && i == sheets - 1) {
        final line = Paint()
          ..color = look.faint.withValues(alpha: .6)
          ..strokeWidth = math.max(1, size.height * .03)
          ..strokeCap = StrokeCap.round;
        for (final (n, reach) in const [.62, .7, .52].indexed) {
          final y = sheet.top + h * (.26 + n * .2);
          canvas.drawLine(
            Offset(sheet.left + w * .18, y),
            Offset(sheet.left + w * (.18 + reach), y),
            line,
          );
        }
      }
      canvas
        ..drawRect(sheet, edge)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(PilePainter old) =>
      old.count != count || old.look != look || old.turned != turned;
}
