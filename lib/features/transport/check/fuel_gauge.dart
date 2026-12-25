import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// A fuel gauge like the one on the dashboard, with buttons to set it.
class FuelField extends StatelessWidget {
  const FuelField({super.key, required this.percent, required this.onChanged});

  final int percent;
  final ValueChanged<int> onChanged;

  /// At or below this it is time to fill up.
  static const low = 20;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            const label = 'Fuel level', dial = 116.0, gap = 20.0;
            final gauge = Center(child: FuelGauge(percent, width: dial));
            final field = CountField(
              label: label,
              value: percent,
              onChanged: onChanged,
              step: 5,
              format: (n) => Fmt.percent(n / 100),
            );
            // Side by side only where the label keeps its words whole.
            final word = [
              for (final w in label.split(' '))
                lineWidth(context, w, FieldLabel.styleIn(context)),
            ].reduce(math.max);
            final roomy =
                box.maxWidth >= dial + gap + word + 8 + CountField.counter &&
                MediaQuery.textScalerOf(context).scale(1) < 1.3;
            return roomy
                ? Row(
                    children: [
                      gauge,
                      const SizedBox(width: gap),
                      Expanded(child: field),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 8,
                    children: [gauge, field],
                  );
          },
        ),
        Unfold(
          open: percent <= low,
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              children: [
                Icon(
                  Symbols.local_gas_station_rounded,
                  size: 20,
                  color: p.warnText,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Fill up before the next run.',
                    style: context.type.small.copyWith(color: p.warnText),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The dial on its own.
class FuelGauge extends StatelessWidget {
  const FuelGauge(this.percent, {super.key, required this.width});

  final int percent;
  final double width;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Fuel ${Fmt.percent(percent / 100)}',
    excludeSemantics: true,
    child: TweenAnimationBuilder(
      tween: Tween(end: percent / 100),
      duration: context.motion(Motion.scene),
      curve: Motion.pop,
      builder: (context, level, _) => CustomPaint(
        size: Size(width, width * .62),
        painter: _GaugePainter(level, context.colors, context.type),
      ),
    ),
  );
}

class _GaugePainter extends CustomPainter {
  const _GaugePainter(this.level, this.p, this.type);

  final double level;
  final Palette p;
  final AppType type;

  // The dial opens upwards, a little more than half a turn short of flat.
  static const _start = math.pi * 1.08;
  static const _sweep = math.pi * .84;

  @override
  void paint(Canvas canvas, Size size) {
    final hub = Offset(size.width / 2, size.height * .9);
    final r = size.width * .46;
    final rim = Rect.fromCircle(center: hub, radius: r);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    final low = level <= FuelField.low / 100 + .001;
    canvas
      ..drawArc(rim, _start, _sweep, false, arc..color = p.tint(p.ink, .1))
      ..drawArc(
        rim,
        _start,
        _sweep * level.clamp(0.0, 1.0),
        false,
        arc..color = low ? p.warn : p.accent,
      );
    for (final (at, word) in const [(.0, 'E'), (1.0, 'F')]) {
      final angle = _start + _sweep * at;
      final painter = TextPainter(
        text: TextSpan(
          text: word,
          style: type.caption.copyWith(
            fontWeight: FontWeight.w700,
            color: p.inkSoft,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(
        canvas,
        hub +
            Offset.fromDirection(angle, r - 17) -
            painter.size.center(Offset.zero),
      );
      painter.dispose();
    }
    final angle = _start + _sweep * level.clamp(-.03, 1.03);
    canvas
      ..drawLine(
        hub,
        hub + Offset.fromDirection(angle, r - 9),
        Paint()
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..color = p.ink,
      )
      ..drawCircle(hub, 7, Paint()..color = p.ink);
  }

  @override
  bool shouldRepaint(_GaugePainter old) => old.level != level || old.p != p;
}
