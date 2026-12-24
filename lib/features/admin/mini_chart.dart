import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// A chart the size of an icon, drawn from the same numbers as the big one, so
/// that a question already shows the shape of its answer.
class MiniChart extends StatelessWidget {
  /// One line for each series.
  const MiniChart.lines(this.series, {super.key}) : _form = _Form.lines;

  /// Bars that lie down, longest possible first: the first series only.
  const MiniChart.ranks(this.series, {super.key}) : _form = _Form.ranks;

  /// Standing bars. The second series is a part of the first.
  const MiniChart.parts(this.series, {super.key}) : _form = _Form.parts;

  final List<List<double>> series;
  final _Form _form;

  static const width = 56.0;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return ExcludeSemantics(
      child: Container(
        width: width,
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: p.wash,
          borderRadius: BorderRadius.circular(14),
        ),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: context.motion(Motion.scene),
          curve: Motion.enter,
          builder: (context, t, _) => CustomPaint(
            painter: _MiniPainter(
              form: _form,
              series: series,
              color: p.series.first,
              pale: Color.lerp(p.wash, p.series.first, .36)!,
              t: t,
            ),
          ),
        ),
      ),
    );
  }
}

enum _Form { lines, ranks, parts }

class _MiniPainter extends CustomPainter {
  const _MiniPainter({
    required this.form,
    required this.series,
    required this.color,
    required this.pale,
    required this.t,
  });

  final _Form form;
  final List<List<double>> series;
  final Color color;
  final Color pale;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final all = [for (final s in series) ...s];
    if (all.isEmpty) return;
    final high = all.reduce(math.max), low = all.reduce(math.min);
    if (high <= 0) return;
    switch (form) {
      case _Form.lines:
        final span = math.max(high - low, 1e-6);
        final pen = Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = series.length > 1 ? 1.8 : 2.2;
        canvas
          ..save()
          ..clipRect(Rect.fromLTRB(-3, -3, (size.width + 6) * t, 60));
        for (final (i, s) in series.indexed) {
          if (s.length < 2) continue;
          final path = Path();
          for (final (n, v) in s.indexed) {
            final at = Offset(
              size.width * n / (s.length - 1),
              size.height * (1 - (v - low) / span),
            );
            n == 0 ? path.moveTo(at.dx, at.dy) : path.lineTo(at.dx, at.dy);
          }
          canvas.drawPath(path, pen..color = i.isEven ? color : pale);
        }
        canvas.restore();
      case _Form.ranks:
        // A few from top to bottom: more would be too fine to see.
        final values = series.first;
        final count = math.min(values.length, 5);
        final step = size.height / count;
        for (var i = 0; i < count; i++) {
          final v = values[i * (values.length - 1) ~/ math.max(1, count - 1)];
          _bar(
            canvas,
            Rect.fromLTWH(0, step * i, size.width * v / high * t, step * .64),
            color,
          );
        }
      case _Form.parts:
        final [whole, part] = series;
        final step = size.width / whole.length;
        Rect bar(int i, double v) {
          final h = size.height * v / high * t;
          return Rect.fromLTWH(step * i, size.height - h, step * .68, h);
        }

        for (var i = 0; i < whole.length; i++) {
          _bar(canvas, bar(i, whole[i]), pale);
          _bar(canvas, bar(i, part[i]), color);
        }
    }
  }

  void _bar(Canvas canvas, Rect rect, Color color) => canvas.drawRRect(
    RRect.fromRectAndRadius(rect, const Radius.circular(1.2)),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(_MiniPainter old) =>
      old.t != t || old.series != series || old.color != color;
}
