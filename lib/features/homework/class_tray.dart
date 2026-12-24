import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import 'paper_look.dart';
import 'pen_moves.dart';

/// Where one student's work is, from the teacher's side.
enum TrayPlace { missing, waiting, marked }

/// A sheet for everyone in the class: an empty outline until it is handed in,
/// and a red tick once it is marked.
class ClassTray extends StatelessWidget {
  const ClassTray(this.places, {super.key});

  final List<TrayPlace> places;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, box) {
          // Two rows on a phone, and never larger than a thumbnail.
          final across = math.max(
            (places.length / 2).ceil(),
            (box.maxWidth / 40).floor(),
          );
          final step = math.min(40.0, box.maxWidth / across);
          final rows = (places.length / across).ceil();
          return TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: context.motion(const Duration(milliseconds: 1100)),
            builder: (context, t, _) => CustomPaint(
              size: Size(double.infinity, rows * step * 1.32),
              painter: _TrayPainter(
                places: places,
                across: across,
                step: step,
                t: t,
                look: PaperLook.of(context),
                gap: p.inkFaint.withValues(alpha: .55),
                pen: p.pen,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TrayPainter extends CustomPainter {
  const _TrayPainter({
    required this.places,
    required this.across,
    required this.step,
    required this.t,
    required this.look,
    required this.gap,
    required this.pen,
  });

  final List<TrayPlace> places;
  final int across;
  final double step;
  final double t;
  final PaperLook look;
  final Color gap;
  final Color pen;

  @override
  void paint(Canvas canvas, Size size) {
    final w = step * .76, h = step * 1.02;
    for (final (i, place) in places.indexed) {
      final corner = Offset(i % across * step, i ~/ across * step * 1.32);
      final sheet = corner & Size(w, h);
      if (place == TrayPlace.missing) {
        _outline(canvas, sheet);
        continue;
      }
      // Papers land one after another.
      final wait = i / places.length * .6;
      final land = Motion.pop.transform(((t - wait) / .4).clamp(0.0, 1.0));
      if (land <= 0) continue;
      canvas
        ..save()
        ..translate(sheet.center.dx, sheet.center.dy)
        ..rotate((i * 5 % 7 - 3) * .012)
        ..scale(land)
        ..translate(-w / 2, -h / 2)
        ..drawRect(Offset.zero & sheet.size, Paint()..color = look.face);
      final line = Paint()
        ..color = look.faint.withValues(alpha: .5)
        ..strokeWidth = 1.2;
      for (final (n, reach) in const [.6, .66, .5].indexed) {
        final y = h * (.24 + n * .18);
        canvas.drawLine(
          Offset(w * .17, y),
          Offset(w * (.17 + reach), y),
          line,
        );
      }
      canvas.drawRect(
        Offset.zero & sheet.size,
        Paint()
          ..color = look.edge
          ..style = PaintingStyle.stroke,
      );
      if (place == TrayPlace.marked) {
        canvas.drawPath(
          strokePath(tickAt(.5, .72), w * 3.2, Offset(-w * 1.04, -h * .98)),
          Paint()
            ..color = pen
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
      }
      canvas.restore();
    }
  }

  /// A gap in the tray, where a sheet should be.
  void _outline(Canvas canvas, Rect sheet) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(sheet.deflate(.5), const Radius.circular(3)),
      );
    final paint = Paint()
      ..color = gap
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 6) {
        canvas.drawPath(metric.extractPath(d, d + 3.2), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_TrayPainter old) =>
      old.t != t ||
      old.places != places ||
      old.look != look ||
      old.step != step;
}
