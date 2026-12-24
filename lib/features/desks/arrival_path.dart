import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// The morning as a path from the first bell to now, with everyone who came in
/// late standing where they arrived.
class ArrivalPath extends StatelessWidget {
  const ArrivalPath(this.lates, {super.key});

  /// Today's, in any order.
  final List<LateArrival> lates;

  static const _face = 36.0;
  static const _rise = 40.0;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final fmt = context.fmt;
    final now = context.select((SchoolClock c) => c.minuteOfDay);
    final directory = context.watch<DirectoryStore>();
    final span = math.max(30, now - TimetableStore.dayStart);
    final sorted = [...lates]..sort((a, b) => a.at.compareTo(b.at));
    return ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, box) {
              final travel = box.maxWidth - _face;
              // Whoever would stand on someone's toes goes one step up.
              final ends = <double>[];
              final placed = [
                for (final l in sorted)
                  () {
                    final minute = l.at.hour * 60 + l.at.minute;
                    final x =
                        ((minute - TimetableStore.dayStart) / span).clamp(
                          0.0,
                          1.0,
                        ) *
                        travel;
                    var step = ends.indexWhere((e) => x >= e);
                    if (step < 0) step = ends.length < 3 ? ends.length : 2;
                    if (step == ends.length) ends.add(0);
                    ends[step] = x + _face + 3;
                    return (late: l, x: x, step: step);
                  }(),
              ];
              final height = _rise * math.max(1, ends.length) + 30;
              return SizedBox(
                height: height,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _PathPainter(
                          line: p.line,
                          walked: p.accent,
                          sun: p.sun,
                          stems: [
                            for (final s in placed)
                              (s.x + _face / 2, s.step * _rise),
                          ],
                        ),
                      ),
                    ),
                    for (final s in placed)
                      Positioned(
                        key: ValueKey(s.late.id),
                        left: s.x,
                        bottom: 24 + s.step * _rise,
                        child: Reveal(
                          order: placed.indexOf(s) + 2,
                          from: const Offset(0, -30),
                          child: Avatar(
                            directory.find(s.late.studentId),
                            size: _face,
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(fmt.minute(TimetableStore.dayStart), style: type.caption),
              Text('Now', style: type.caption),
            ],
          ),
        ],
      ),
    );
  }
}

class _PathPainter extends CustomPainter {
  const _PathPainter({
    required this.line,
    required this.walked,
    required this.sun,
    required this.stems,
  });

  final Color line;
  final Color walked;
  final Color sun;

  /// Where each person stands, and how far above the path.
  final List<(double x, double up)> stems;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height - 10;
    const inset = ArrivalPath._face / 2;
    final end = Offset(size.width - inset, y);
    final path = Paint()
      ..color = walked
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(Offset(inset, y), end, path)
      // The first bell.
      ..drawLine(Offset(inset, y - 8), Offset(inset, y + 8), path);
    for (final (x, up) in stems) {
      canvas.drawLine(
        Offset(x, y),
        Offset(x, y - 16 - up),
        Paint()
          ..color = walked
          ..strokeWidth = 2.5,
      );
    }
    canvas.drawCircle(end, 9, Paint()..color = sun);
  }

  @override
  bool shouldRepaint(_PathPainter old) =>
      old.stems.length != stems.length ||
      old.walked != walked ||
      old.line != line;
}
