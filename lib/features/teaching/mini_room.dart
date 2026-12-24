import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'register_board.dart';

/// The seating plan in miniature: a board and a dot for every student.
///
/// Purely a picture. Put the same facts in words beside it.
class MiniRoom extends StatelessWidget {
  const MiniRoom(this.marks, {super.key, this.width = 96});

  /// One per student in roll order. Null is a seat nobody has marked yet.
  final List<AttendanceMark?> marks;
  final double width;

  static const _across = 4;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final rows = (marks.length / _across).ceil();
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: context.motion(const Duration(milliseconds: 900)),
        builder: (context, t, _) => CustomPaint(
          size: Size(width, width * (.26 + rows * .19)),
          painter: _MiniRoomPainter(marks: marks, palette: p, t: t),
        ),
      ),
    );
  }
}

class _MiniRoomPainter extends CustomPainter {
  const _MiniRoomPainter({
    required this.marks,
    required this.palette,
    required this.t,
  });

  final List<AttendanceMark?> marks;
  final Palette palette;

  /// Seats arrive front to back as this runs from 0 to 1.
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final p = palette;
    final unit = size.width / 100;
    final board = RRect.fromRectAndRadius(
      Rect.fromLTWH(14 * unit, 0, 72 * unit, 13 * unit),
      Radius.circular(3.5 * unit),
    );
    canvas
      ..drawRRect(board, Paint()..color = RegisterBoard.wood(p))
      ..drawRRect(board.deflate(2 * unit), Paint()..color = p.hillShade);
    const across = MiniRoom._across;
    final rows = (marks.length / across).ceil();
    for (final (i, mark) in marks.indexed) {
      final row = i ~/ across;
      final col = i % across;
      final arrive = Motion.pop.transform(
        ((t * (rows + 4) - row) / 4).clamp(0, 1),
      );
      // Two pairs of desks with an aisle between them.
      final x = switch (col) {
        0 => 13.0,
        1 => 33.0,
        2 => 67.0,
        _ => 87.0,
      };
      final center = Offset(x * unit, (32 + row * 19) * unit);
      final r = 6.6 * unit * arrive;
      if (r <= 0) continue;
      final seat = RRect.fromRectAndRadius(
        Rect.fromCircle(center: center, radius: r),
        Radius.circular(r * .5),
      );
      final outline = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8 * unit;
      switch (mark) {
        case null:
          canvas.drawRRect(
            seat.deflate(.9 * unit),
            outline..color = p.inkFaint.withValues(alpha: .55),
          );
        case AttendanceMark.present:
          canvas.drawRRect(seat, Paint()..color = p.good);
        case AttendanceMark.late:
          canvas
            ..save()
            ..translate(center.dx, center.dy)
            ..rotate(-math.pi / 9)
            ..translate(-center.dx, -center.dy)
            ..drawRRect(seat, Paint()..color = p.warn)
            ..restore();
        case AttendanceMark.absent:
          final d = r * .8;
          outline
            ..color = p.bad
            ..strokeWidth = 2.8 * unit
            ..strokeCap = StrokeCap.round;
          canvas
            ..drawLine(
              center.translate(-d, -d),
              center.translate(d, d),
              outline,
            )
            ..drawLine(
              center.translate(-d, d),
              center.translate(d, -d),
              outline,
            );
        case AttendanceMark.excused:
          canvas.drawRRect(
            seat,
            Paint()..color = p.inkFaint.withValues(alpha: .35),
          );
      }
    }
  }

  @override
  bool shouldRepaint(_MiniRoomPainter old) =>
      old.t != t || old.marks != marks || old.palette != palette;
}
