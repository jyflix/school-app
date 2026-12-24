import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// Something a person said: a rounded shape with a tail towards them.
class Bubble extends StatelessWidget {
  const Bubble({
    super.key,
    required this.child,
    this.mine = false,
    this.color,
    this.waiting = false,
    this.focused = false,
    this.padding = const EdgeInsets.fromLTRB(18, 14, 18, 15),
  });

  final Widget child;

  /// Whether the speaker is on the right, where the reader's own words go.
  final bool mine;

  /// Defaults to the accent for the reader's own words, and the panel colour for
  /// everyone else's.
  final Color? color;

  /// A dashed outline, for words that are not there yet.
  final bool waiting;

  /// A solid outline, while someone is writing in it.
  final bool focused;
  final EdgeInsets padding;

  /// How far the tail reaches below the bubble.
  static const tail = 11.0;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return CustomPaint(
      painter: _BubblePainter(
        right: mine,
        fill: waiting ? null : color ?? (mine ? p.accent : p.surface),
        edge: waiting
            ? p.inkFaint
            : focused
            ? p.accent
            : null,
        dashed: waiting,
      ),
      child: Padding(
        padding: padding + const EdgeInsets.only(bottom: tail),
        child: child,
      ),
    );
  }
}

class _BubblePainter extends CustomPainter {
  const _BubblePainter({
    required this.right,
    required this.fill,
    required this.edge,
    required this.dashed,
  });

  final bool right;
  final Color? fill;
  final Color? edge;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    if (right) {
      canvas
        ..save()
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    final w = size.width;
    final h = size.height - Bubble.tail;
    final r = math.min(22.0, h / 2);
    // One outline, tail and all, so a dashed edge runs round it cleanly.
    final shape = Path()
      ..moveTo(r, 0)
      ..lineTo(w - r, 0)
      ..arcToPoint(Offset(w, r), radius: Radius.circular(r))
      ..lineTo(w, h - r)
      ..arcToPoint(Offset(w - r, h), radius: Radius.circular(r))
      ..lineTo(42, h)
      ..quadraticBezierTo(31, h + 9, 16, h + Bubble.tail)
      ..quadraticBezierTo(23, h + 4, 22, h)
      ..arcToPoint(Offset(0, h - r), radius: Radius.circular(r))
      ..lineTo(0, r)
      ..arcToPoint(Offset(r, 0), radius: Radius.circular(r))
      ..close();
    if (fill case final fill?) canvas.drawPath(shape, Paint()..color = fill);
    if (edge case final edge?) {
      final pen = Paint()
        ..color = edge
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = dashed ? 1.8 : 2;
      if (dashed) {
        final metric = shape.computeMetrics().first;
        for (var at = 0.0; at < metric.length; at += 10) {
          canvas.drawPath(metric.extractPath(at, at + 4.5), pen);
        }
      } else {
        canvas.drawPath(shape, pen);
      }
    }
    if (right) canvas.restore();
  }

  @override
  bool shouldRepaint(_BubblePainter old) =>
      old.right != right ||
      old.fill != fill ||
      old.edge != edge ||
      old.dashed != dashed;
}

/// Grows its child out of the corner where the speaker is.
class SpeakUp extends StatelessWidget {
  const SpeakUp({
    super.key,
    required this.child,
    this.mine = false,
    this.order = 0,
  });

  final Widget child;
  final bool mine;

  /// Later ones wait for the ones before.
  final int order;

  static const _each = Duration(milliseconds: 480);
  static const _gap = Duration(milliseconds: 260);

  @override
  Widget build(BuildContext context) {
    final total = _each + _gap * order;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: context.motion(total),
      curve: Interval((_gap * order).inMilliseconds / total.inMilliseconds, 1),
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: (t * 3).clamp(0, 1),
        child: Transform.scale(
          scale: .55 + .45 * Motion.pop.transform(t),
          alignment: mine ? Alignment.bottomRight : Alignment.bottomLeft,
          child: child,
        ),
      ),
    );
  }
}
