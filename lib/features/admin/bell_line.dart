import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// The bells of a school day down one line, each stretch as long as it lasts.
/// The sun sits where the day is now.
class BellLine extends StatelessWidget {
  const BellLine({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final fmt = context.fmt;
    final clock = context.watch<SchoolClock>();
    final now = isSchoolDay(clock.today) ? clock.minuteOfDay : -1;
    const bells = TimetableStore.bells;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final b in bells) _Stretch(b, now: b.contains(now) ? now : null),
        Row(
          children: [
            SizedBox(
              width: _Stretch.timeWidth(context),
              child: Text(fmt.bell(bells.last.end), style: type.small),
            ),
            SizedBox(
              width: _Stretch.rail,
              child: Icon(
                Symbols.home_rounded,
                size: 20,
                fill: 1,
                color: p.inkFaint,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                'Home time',
                style: type.small.copyWith(color: p.ink),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Stretch extends StatelessWidget {
  const _Stretch(this.period, {this.now});

  final Period period;

  /// The minute of the day, when it falls in this stretch.
  final int? now;

  static const rail = 26.0;

  static double timeWidth(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(54);

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final lesson = period.kind == PeriodKind.lesson;
    final length = period.end - period.start;
    final text = MediaQuery.textScalerOf(context).scale(10) / 10;
    // Large text leaves no room beside the name.
    final below = context.largeText || context.cramped;
    // As long as it lasts, but never too short to read.
    final height = math.max(length * 1.25, (below ? 54 : 32) * text);
    final name = Text(
      period.label,
      style: lesson ? type.row : type.small.copyWith(color: p.inkSoft),
    );
    final end = now != null
        ? const Tag('Now', tone: Tone.live)
        : Text(Fmt.minutes(length), style: type.small);
    final share = now == null ? null : (now! - period.start) / length;
    return MergeSemantics(
      child: SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: timeWidth(context),
              child: Text(
                context.fmt.bell(period.start),
                style: type.small.copyWith(
                  color: now == null ? p.inkSoft : p.ink,
                  fontWeight: now == null ? null : FontWeight.w700,
                ),
              ),
            ),
            SizedBox(
              width: rail,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.topCenter,
                children: [
                  Positioned(
                    top: 2,
                    bottom: 2,
                    child: Container(
                      width: lesson ? 12 : 4,
                      decoration: BoxDecoration(
                        color: lesson ? p.hill : p.line,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
                  if (share != null)
                    Positioned(
                      top: height * share - 13,
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: p.sun,
                          shape: BoxShape.circle,
                          border: Border.all(color: p.canvas, width: 3),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: below
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [name, end],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: name),
                        end,
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
