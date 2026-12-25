import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import 'paper_look.dart';
import 'pen_moves.dart';

/// Picks a score in halves: slide the red pen along the ruler, tap it, or use
/// the step on either side.
class ScorePicker extends StatelessWidget {
  const ScorePicker({
    super.key,
    required this.value,
    required this.max,
    required this.onChanged,
  });

  /// Null until a score has been given.
  final double? value;
  final int max;
  final ValueChanged<double> onChanged;

  void _step(double by) {
    // Taking points off a page without a score starts from full marks.
    final from = value ?? (by < 0 ? max - by : 0);
    final next = (from + by).clamp(0.0, max.toDouble());
    if (next != value) onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final surface = context.colors.surface;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: 6,
      children: [
        RoundButton(
          icon: Symbols.remove_rounded,
          label: 'Half a point less',
          onTap: value == 0 ? null : () => _step(-.5),
          size: 44,
          iconSize: 22,
          background: surface,
        ),
        Expanded(
          child: ScoreRuler(value: value, max: max, onChanged: onChanged),
        ),
        RoundButton(
          icon: Symbols.add_rounded,
          label: 'Half a point more',
          onTap: value == max ? null : () => _step(.5),
          size: 44,
          iconSize: 22,
          background: surface,
        ),
      ],
    );
  }
}

/// A wooden ruler with the red pen on it. The pen lies across the top until
/// there is a score, then stands at it.
class ScoreRuler extends StatelessWidget {
  const ScoreRuler({
    super.key,
    required this.value,
    required this.max,
    required this.onChanged,
  });

  final double? value;
  final int max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final value = this.value;
    void set(double v) {
      final next = ((v * 2).round() / 2).clamp(0.0, max.toDouble());
      if (next == value) return;
      Haptic.tick(context);
      onChanged(next);
    }

    String spoken(double? v) =>
        v == null ? 'No score yet' : '${Fmt.score(v)} out of $max';
    final numbers = context.type.caption.copyWith(
      color: p.isDark ? const Color(0xFFE9D9B4) : const Color(0xFF6A4E1C),
      height: 1.1,
    );
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    final wood = 17 + scaler.scale(numbers.fontSize!) * 1.1;
    return Semantics(
      slider: true,
      label: 'Score',
      value: spoken(value),
      increasedValue: spoken(math.min(max.toDouble(), (value ?? -.5) + .5)),
      decreasedValue: spoken(math.max(0, (value ?? .5) - .5)),
      onIncrease: () => set((value ?? -.5) + .5),
      onDecrease: () => set((value ?? .5) - .5),
      child: LayoutBuilder(
        builder: (context, box) {
          double at(double x) =>
              (x - _RulerPainter.pad) /
              (box.maxWidth - _RulerPainter.pad * 2) *
              max;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            // Not before the finger is up: where the ruler lies on the page, a
            // finger that comes down on it may only want to scroll.
            onTapUp: (d) => set(at(d.localPosition.dx)),
            onHorizontalDragStart: (d) => set(at(d.localPosition.dx)),
            onHorizontalDragUpdate: (d) => set(at(d.localPosition.dx)),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: value == null ? 0 : 1),
              duration: context.motion(Motion.slow),
              curve: Motion.move,
              builder: (context, up, _) => TweenAnimationBuilder<double>(
                tween: Tween(end: value ?? max * .3),
                duration: context.motion(Motion.quick),
                curve: Curves.easeOut,
                builder: (context, v, _) => CustomPaint(
                  size: Size(double.infinity, _RulerPainter.pen + wood),
                  painter: _RulerPainter(
                    value: v,
                    up: up,
                    max: max,
                    wood: p.isDark
                        ? const Color(0xFF4A3C22)
                        : const Color(0xFFF2DDAE),
                    edge: p.isDark
                        ? const Color(0xFF6C5930)
                        : const Color(0xFFD9BC80),
                    look: (ink: p.pen, cone: PaperLook.of(context).back),
                    numbers: numbers,
                    scaler: scaler,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _RulerPainter extends CustomPainter {
  const _RulerPainter({
    required this.value,
    required this.up,
    required this.max,
    required this.wood,
    required this.edge,
    required this.look,
    required this.numbers,
    required this.scaler,
  });

  final double value;

  /// 0 while the pen lies on the ruler, 1 once it stands at a score.
  final double up;
  final int max;
  final Color wood;
  final Color edge;
  final PenLook look;
  final TextStyle numbers;
  final TextScaler scaler;

  /// Wood past the first and last mark, so that a finger can reach them.
  static const pad = 13.0;

  /// Room above the wood for the pen.
  static const pen = 40.0;

  @override
  void paint(Canvas canvas, Size size) {
    final step = (size.width - pad * 2) / max;
    double x(num v) => pad + v * step;
    canvas
      ..drawRRect(
        RRect.fromLTRBR(
          0,
          pen,
          size.width,
          size.height,
          const Radius.circular(4),
        ),
        Paint()..color = wood,
      )
      ..drawRRect(
        RRect.fromLTRBR(
          .5,
          pen + .5,
          size.width - .5,
          size.height - .5,
          const Radius.circular(3.5),
        ),
        Paint()
          ..color = edge
          ..style = PaintingStyle.stroke,
      );
    _marks(canvas, x, step);
    if (up > 0) {
      canvas.drawLine(
        Offset(x(0), pen + 1),
        Offset(x(0) + (x(value) - x(0)) * up, pen + 1),
        Paint()
          ..color = look.ink
          ..strokeWidth = 3.4
          ..strokeCap = StrokeCap.round,
      );
    }
    // Near the right end the pen leans the other way, to stay on the desk.
    final right = ((x(value) - (size.width - 96)) / 70).clamp(0.0, 1.0);
    paintPen(
      canvas,
      Offset(x(value), lerpDouble(pen - 6, pen, up)!),
      look,
      size: lerpDouble(.82, .36, up)!,
      angle: lerpDouble(1.52, .5 - Curves.easeInOut.transform(right), up)!,
    );
  }

  void _marks(Canvas canvas, double Function(num v) x, double step) {
    // Halves only show where there is room to tell them apart.
    final every = step >= 8 ? .5 : 1.0;
    final numbered = max <= 12 ? 2 : 5;
    final ink = Paint()..strokeCap = StrokeCap.round;
    for (var v = 0.0; v <= max; v += every) {
      final whole = v == v.roundToDouble();
      // The last number would run into the one before it when they are close.
      final named =
          whole && (v == max || (v % numbered == 0 && max - v > numbered / 3));
      canvas.drawLine(
        Offset(x(v), pen + 2),
        Offset(
          x(v),
          pen +
              (named
                  ? 13
                  : whole
                  ? 9
                  : 6),
        ),
        ink
          ..color = numbers.color!.withValues(alpha: named ? 1 : .55)
          ..strokeWidth = named ? 1.6 : 1.2,
      );
      if (!named) continue;
      final text = TextPainter(
        text: TextSpan(text: '${v.round()}', style: numbers),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      text.paint(canvas, Offset(x(v) - text.width / 2, pen + 14));
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(_RulerPainter old) =>
      old.value != value ||
      old.up != up ||
      old.max != max ||
      old.wood != wood ||
      old.look != look ||
      old.scaler != scaler;
}
