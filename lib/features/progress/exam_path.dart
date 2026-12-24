import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// One flag on the path: a paper, and the day it is sat.
typedef PathFlag = ({DateTime date, String subjectId});

/// The days between now and the exams, walked along the top of a hill. The sun
/// stands on today and every paper is a flag in its subject's colour.
class ExamPath extends StatefulWidget {
  const ExamPath({
    super.key,
    required this.from,
    required this.flags,
    this.fromLabel = 'Today',
    this.showSun = true,
    this.height = 150,
  });

  final DateTime from;

  /// In date order.
  final List<PathFlag> flags;
  final String fromLabel;

  /// Off when the path does not begin today.
  final bool showSun;
  final double height;

  @override
  State<ExamPath> createState() => _ExamPathState();
}

class _ExamPathState extends State<ExamPath>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    context.calm ? _controller.value = 1 : _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return ExcludeSemantics(
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: CustomPaint(
          painter: _PathPainter(
            grow: _controller,
            from: widget.from,
            flags: widget.flags,
            fromLabel: widget.fromLabel,
            lastLabel: widget.flags.isEmpty
                ? ''
                : context.fmt.shortDate(widget.flags.last.date),
            firstLabel: widget.flags.isEmpty
                ? ''
                : context.fmt.shortDate(widget.flags.first.date),
            showSun: widget.showSun,
            hill: p.hill,
            far: Color.lerp(p.hill, p.wash, p.isDark ? .55 : .7)!,
            pole: p.ink,
            sun: p.sun,
            style: context.type.caption.copyWith(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _PathPainter extends CustomPainter {
  _PathPainter({
    required this.grow,
    required this.from,
    required this.flags,
    required this.fromLabel,
    required this.firstLabel,
    required this.lastLabel,
    required this.showSun,
    required this.hill,
    required this.far,
    required this.pole,
    required this.sun,
    required this.style,
  }) : super(repaint: grow);

  final Animation<double> grow;
  final DateTime from;
  final List<PathFlag> flags;
  final String fromLabel;
  final String firstLabel;
  final String lastLabel;
  final bool showSun;
  final Color hill;
  final Color far;
  final Color pole;
  final Color sun;
  final TextStyle style;

  static const _inset = 30.0;

  /// The top of the hill at [u], from 0 on the left to 1 on the right.
  static double _ridge(double u, double h) =>
      h * .6 + math.sin(u * math.pi * 2.1 + .5) * h * .055 - u * h * .06;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final behind = Path()..moveTo(0, h);
    final front = Path()..moveTo(0, h);
    for (var x = 0.0; x <= w + 6; x += 6) {
      final u = x / w;
      behind.lineTo(x, h * .5 + math.sin(u * math.pi * 1.7 + 2.4) * h * .13);
      front.lineTo(x, _ridge(u, h));
    }
    canvas
      ..drawPath(
        behind
          ..lineTo(w, h)
          ..close(),
        Paint()..color = far,
      )
      ..drawPath(
        front
          ..lineTo(w, h)
          ..close(),
        Paint()..color = hill,
      );
    if (flags.isEmpty) return;

    final days = math.max(1, daysBetween(from, flags.last.date));
    Offset spot(int day) {
      // A paper today stands beside the sun rather than behind it.
      final share = day / days;
      final start = showSun ? _inset : _inset - 8;
      final x = start + (w - _inset - 8 - start) * share;
      return Offset(x, _ridge(x / w, h));
    }

    _steps(canvas, days, spot);
    _flags(canvas, h, spot);
    if (showSun) _sun(canvas, spot(0));
    _labels(canvas, size, spot);
  }

  /// A step for each day: a full one for school days, a small one at weekends.
  void _steps(Canvas canvas, int days, Offset Function(int) spot) {
    final every = days > 70 ? 7 : 1;
    final shown = Curves.easeOut.transform((grow.value / .6).clamp(0, 1));
    for (var d = 0; d <= days; d += every) {
      if (d / days > shown) break;
      final school = isSchoolDay(addDays(from, d));
      canvas.drawCircle(
        spot(d) + const Offset(0, 11),
        school || every > 1 ? 2.3 : 1.2,
        Paint()..color = Colors.white.withValues(alpha: school ? .9 : .55),
      );
    }
  }

  void _flags(Canvas canvas, double h, Offset Function(int) spot) {
    final n = flags.length;
    // Drawn from the far end, so the next paper is in front.
    for (var i = n - 1; i >= 0; i--) {
      final start = .3 + .4 * i / math.max(1, n);
      final t = Motion.pop.transform(
        ((grow.value - start) / .3).clamp(0.0, 1.0),
      );
      if (t <= 0) continue;
      final next = i == 0;
      final day = daysBetween(from, flags[i].date);
      final foot =
          spot(day) + Offset(day == 0 && showSun ? 24 : 0, day == 0 ? -2 : 0);
      final tall = (next ? h * .5 : h * (i.isEven ? .3 : .36)) * t;
      final top = foot - Offset(0, tall);
      canvas.drawLine(
        foot + const Offset(0, 2),
        top,
        Paint()
          ..color = pole
          ..strokeWidth = next ? 2.6 : 1.8
          ..strokeCap = StrokeCap.round,
      );
      // Flags fly backwards, over the path still to walk.
      final wide = (next ? 32.0 : 15.0) * t, deep = next ? 22.0 : 12.0;
      canvas.drawPath(
        Path()
          ..moveTo(top.dx, top.dy)
          ..lineTo(top.dx - wide, top.dy + deep * .5)
          ..lineTo(top.dx, top.dy + deep)
          ..close(),
        Paint()..color = SubjectLook.of(flags[i].subjectId).color,
      );
    }
  }

  void _sun(Canvas canvas, Offset at) {
    final t = Motion.pop.transform((grow.value / .35).clamp(0, 1));
    canvas
      ..drawCircle(
        at - const Offset(0, 14),
        20 * t,
        Paint()..color = sun.withValues(alpha: .28),
      )
      ..drawCircle(at - const Offset(0, 14), 13 * t, Paint()..color = sun);
  }

  void _labels(Canvas canvas, Size size, Offset Function(int) spot) {
    final first = daysBetween(from, flags.first.date);
    final last = daysBetween(from, flags.last.date);
    var free = 0.0;
    void label(String text, double x, {bool end = false}) {
      final t = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
      )..layout();
      final left = (end ? size.width - 14 - t.width : x - t.width / 2).clamp(
        14.0,
        size.width - 14 - t.width,
      );
      // Leave one out rather than let two run together.
      if (left >= free) {
        t.paint(canvas, Offset(left, size.height - t.height - 9));
        free = left + t.width + 12;
      }
      t.dispose();
    }

    label(fromLabel, spot(0).dx);
    if (first > 0) label(firstLabel, spot(first).dx);
    if (last > first) label(lastLabel, size.width, end: true);
  }

  @override
  bool shouldRepaint(_PathPainter old) =>
      old.from != from ||
      old.flags != flags ||
      old.hill != hill ||
      old.far != far;
}
