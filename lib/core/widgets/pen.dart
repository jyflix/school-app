import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/academics.dart';
import '../motion/motion.dart';
import '../theme/theme.dart';

/// Somewhere to draw with a finger: a teacher's red pen, or a signature.
///
/// It takes every touch inside it, so a page behind it does not scroll. Turn
/// [enabled] off to let touches through while still showing the drawing.
class PenPad extends StatefulWidget {
  const PenPad({
    super.key,
    required this.strokes,
    required this.onChanged,
    this.color,
    this.width = 3.2,
    this.enabled = true,
    this.label = 'Drawing area',
    this.child,
  });

  final List<PenStroke> strokes;

  /// Called with the whole drawing each time a stroke is finished.
  final ValueChanged<List<PenStroke>> onChanged;

  /// Defaults to the red pen.
  final Color? color;
  final double width;
  final bool enabled;
  final String label;

  /// What is being drawn on.
  final Widget? child;

  @override
  State<PenPad> createState() => _PenPadState();
}

class _PenPadState extends State<PenPad> {
  final _live = ValueNotifier<List<double>>(const []);
  int? _pointer;

  @override
  void dispose() {
    _live.dispose();
    super.dispose();
  }

  void _add(PointerEvent e) {
    final width = context.size!.width;
    final x = (e.localPosition.dx / width).clamp(0.0, 1.0);
    final y = (e.localPosition.dy / width).clamp(
      0.0,
      context.size!.height / width,
    );
    final points = _live.value;
    if (points.length >= 2) {
      final dx = x - points[points.length - 2];
      final dy = y - points.last;
      // Skips jitter smaller than a point or so.
      if (dx * dx + dy * dy < .000012) return;
    }
    _live.value = [...points, x, y];
  }

  void _finish() {
    final points = _live.value;
    _pointer = null;
    _live.value = const [];
    if (points.isEmpty) return;
    widget.onChanged([
      ...widget.strokes,
      // A single touch leaves a dot.
      PenStroke(points.length == 2 ? [...points, ...points] : points),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? context.colors.pen;
    final page = ValueListenableBuilder(
      valueListenable: _live,
      child: widget.child,
      builder: (context, live, child) => CustomPaint(
        foregroundPainter: PenPainter(
          [...widget.strokes, if (live.isNotEmpty) PenStroke(live)],
          color: color,
          width: widget.width,
        ),
        child: child ?? const SizedBox.expand(),
      ),
    );
    if (!widget.enabled) return page;
    return Semantics(
      label: widget.label,
      child: RawGestureDetector(
        gestures: {
          EagerGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                EagerGestureRecognizer.new,
                (_) {},
              ),
        },
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) {
            if (_pointer != null) return;
            _pointer = e.pointer;
            _add(e);
          },
          onPointerMove: (e) {
            if (e.pointer == _pointer) _add(e);
          },
          onPointerUp: (e) {
            if (e.pointer == _pointer) _finish();
          },
          onPointerCancel: (e) {
            if (e.pointer == _pointer) _finish();
          },
          child: page,
        ),
      ),
    );
  }
}

/// Plays a drawing back stroke by stroke, as if it were being written now.
class PenReplay extends StatefulWidget {
  const PenReplay(
    this.strokes, {
    super.key,
    this.color,
    this.width = 3.2,
    this.delay = const Duration(milliseconds: 350),
    this.onDone,
    this.child,
  });

  final List<PenStroke> strokes;
  final Color? color;
  final double width;

  /// How long to wait before the first stroke.
  final Duration delay;
  final VoidCallback? onDone;
  final Widget? child;

  @override
  State<PenReplay> createState() => _PenReplayState();
}

class _PenReplayState extends State<PenReplay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this)
    ..addStatusListener((s) {
      if (s.isCompleted) widget.onDone?.call();
    });
  late double _wait;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _play();
  }

  @override
  void didUpdateWidget(PenReplay old) {
    super.didUpdateWidget(old);
    if (old.strokes != widget.strokes) _play();
  }

  void _play() {
    // About as fast as a hand: longer strokes take longer.
    final length = widget.strokes.fold(0.0, (n, s) => n + _lengthOf(s.points));
    final writing = Duration(
      milliseconds: (length * 620 + widget.strokes.length * 130)
          .clamp(300, 3600)
          .round(),
    );
    final total = widget.delay + writing;
    _wait = widget.delay.inMicroseconds / total.inMicroseconds;
    _controller.duration = total;
    if (context.calm) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? context.colors.pen;
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) => CustomPaint(
        foregroundPainter: PenPainter(
          widget.strokes,
          color: color,
          width: widget.width,
          progress: ((_controller.value - _wait) / (1 - _wait)).clamp(0, 1),
        ),
        child: child ?? const SizedBox.expand(),
      ),
    );
  }
}

double _lengthOf(List<double> points) {
  var length = 0.0;
  for (var i = 2; i + 1 < points.length; i += 2) {
    final dx = points[i] - points[i - 2];
    final dy = points[i + 1] - points[i - 1];
    length += math.sqrt(dx * dx + dy * dy);
  }
  return length;
}

/// Paints pen strokes. [progress] below 1 leaves the end undrawn.
class PenPainter extends CustomPainter {
  const PenPainter(
    this.strokes, {
    required this.color,
    this.width = 3.2,
    this.progress = 1,
  });

  final List<PenStroke> strokes;
  final Color color;
  final double width;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (strokes.isEmpty || progress <= 0) return;
    final ink = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final paths = [for (final s in strokes) _smooth(s.points, size.width)];
    if (progress >= 1) {
      for (final p in paths) {
        canvas.drawPath(p, ink);
      }
      return;
    }
    // The pen lifts briefly between strokes.
    final lift = size.width * .16;
    final metrics = <PathMetric?>[
      for (final p in paths) p.computeMetrics().firstOrNull,
    ];
    final total = metrics.fold(0.0, (n, m) => n + (m?.length ?? 0) + lift);
    var left = total * progress;
    for (final (i, m) in metrics.indexed) {
      if (left <= 0) return;
      final length = m?.length ?? 0;
      if (left >= length) {
        canvas.drawPath(paths[i], ink);
      } else {
        canvas.drawPath(m!.extractPath(0, left), ink);
      }
      left -= length + lift;
    }
  }

  static Path _smooth(List<double> points, double scale) {
    final path = Path()..moveTo(points[0] * scale, points[1] * scale);
    final n = points.length ~/ 2;
    if (n == 2) {
      // Never quite zero long, so that a dot shows.
      return path..lineTo(points[2] * scale + .01, points[3] * scale);
    }
    for (var i = 1; i < n - 1; i++) {
      final x = points[i * 2] * scale, y = points[i * 2 + 1] * scale;
      final nx = points[i * 2 + 2] * scale, ny = points[i * 2 + 3] * scale;
      path.quadraticBezierTo(x, y, (x + nx) / 2, (y + ny) / 2);
    }
    return path..lineTo(points[n * 2 - 2] * scale, points[n * 2 - 1] * scale);
  }

  @override
  bool shouldRepaint(PenPainter old) =>
      old.strokes != strokes ||
      old.progress != progress ||
      old.color != color ||
      old.width != width;
}
