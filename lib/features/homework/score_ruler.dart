import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import 'paper_look.dart';
import 'pen_moves.dart';

/// The ruler with a step down on one side and a step up on the other.
class ScorePicker extends StatelessWidget {
  const ScorePicker({
    super.key,
    required this.value,
    required this.max,
    required this.onChanged,
  });

  final double? value;
  final int max;
  final ValueChanged<double> onChanged;

  void _step(BuildContext context, double by) {
    // Taking points off a page without a score starts from full marks.
    final from = value ?? (by < 0 ? max - by : 0);
    final next = (from + by).clamp(0.0, max.toDouble());
    if (next == value) return;
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) => Row(
    children: [
      _StepButton(
        icon: Symbols.remove_rounded,
        label: 'Half a point less',
        onTap: value == 0 ? null : () => _step(context, -.5),
      ),
      Expanded(
        child: ScoreRuler(value: value, max: max, onChanged: onChanged),
      ),
      _StepButton(
        icon: Symbols.add_rounded,
        label: 'Half a point more',
        onTap: value == max ? null : () => _step(context, .5),
      ),
    ],
  );
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => RoundButton(
    icon: icon,
    label: label,
    onTap: onTap,
    size: 44,
    iconSize: 22,
    background: context.colors.surface,
  );
}

/// Picks a score in halves: slide the red pen along the ruler, or tap it.
class ScoreRuler extends StatelessWidget {
  const ScoreRuler({
    super.key,
    required this.value,
    required this.max,
    required this.onChanged,
  });

  /// Null until a score has been given.
  final double? value;
  final int max;
  final ValueChanged<double> onChanged;

  static const height = 62.0;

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
            onTapDown: (d) => set(at(d.localPosition.dx)),
            onHorizontalDragStart: (d) => set(at(d.localPosition.dx)),
            onHorizontalDragUpdate: (d) => set(at(d.localPosition.dx)),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: value ?? 0),
              duration: context.motion(Motion.quick),
              curve: Curves.easeOut,
              builder: (context, v, _) => CustomPaint(
                size: const Size(double.infinity, height),
                painter: _RulerPainter(
                  value: v,
                  set: value != null,
                  max: max,
                  ink: p.inkSoft,
                  faint: p.inkFaint.withValues(alpha: .55),
                  track: p.line,
                  pen: (
                    ink: p.pen,
                    cone: PaperLook.of(context).back,
                    tip: p.ink,
                  ),
                  label: context.type.caption,
                  scaler: MediaQuery.textScalerOf(context).clamp(
                    maxScaleFactor: 1.3,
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
    required this.set,
    required this.max,
    required this.ink,
    required this.faint,
    required this.track,
    required this.pen,
    required this.label,
    required this.scaler,
  });

  final double value;
  final bool set;
  final int max;
  final Color ink;
  final Color faint;
  final Color track;
  final PenLook pen;
  final TextStyle label;
  final TextScaler scaler;

  /// Room at each end for the pen and the last number.
  static const pad = 13.0;
  static const _line = 39.0;

  @override
  void paint(Canvas canvas, Size size) {
    final step = (size.width - pad * 2) / max;
    double x(num v) => pad + v * step;
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3
      ..color = track;
    canvas.drawLine(Offset(x(0), _line), Offset(x(max), _line), paint);
    // Halves only show where there is room to tell them apart.
    final every = step >= 9 ? .5 : 1.0;
    final numbered = max <= 12 ? 2 : 5;
    paint.strokeWidth = 1.4;
    for (var v = 0.0; v <= max; v += every) {
      final whole = v == v.roundToDouble();
      final named = whole && (v % numbered == 0 || v == max);
      final reach = named
          ? 11.0
          : whole
          ? 7.0
          : 4.0;
      canvas.drawLine(
        Offset(x(v), _line - 3),
        Offset(x(v), _line - 3 - reach),
        paint..color = named ? ink : faint,
      );
      if (!named) continue;
      final text = TextPainter(
        text: TextSpan(text: '${v.round()}', style: label),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      text.paint(canvas, Offset(x(v) - text.width / 2, _line + 4));
      text.dispose();
    }
    if (set) {
      canvas.drawLine(
        Offset(x(0), _line),
        Offset(x(value), _line),
        paint
          ..color = pen.ink
          ..strokeWidth = 4,
      );
    }
    paintPen(
      canvas,
      Offset(x(value), _line - 1),
      pen,
      size: .42,
      opacity: set ? 1 : .55,
      angle: x(value) > size.width - 34 ? -.5 : .5,
    );
  }

  @override
  bool shouldRepaint(_RulerPainter old) =>
      old.value != value ||
      old.set != set ||
      old.max != max ||
      old.ink != ink ||
      old.pen != pen;
}
