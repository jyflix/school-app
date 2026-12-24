import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'chart_plan.dart';

/// What the tiles hang on: a peg for every lesson, the times down the side, and
/// a band behind today.
class ChartPaper extends StatelessWidget {
  const ChartPaper({
    super.key,
    required this.plan,
    this.today,
    this.now,
    this.empty,
    this.opacity = 1,
  });

  final ChartPlan plan;
  final int? today;

  /// The lesson going on, by the bell.
  final int? now;

  /// Where the tile being carried came from.
  final Spot? empty;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    if (opacity <= 0) return const SizedBox.shrink();
    final p = context.colors;
    final fmt = context.fmt;
    final style = context.type.caption.copyWith(fontSize: 12, height: 1.15);
    return ExcludeSemantics(
      child: Opacity(
        opacity: opacity,
        child: CustomPaint(
          painter: _PaperPainter(plan, today, empty, p),
          child: Stack(
            children: [
              for (final b in TimetableStore.bells)
                if (b.kind != PeriodKind.assembly)
                  Positioned(
                    left: 0,
                    top: plan.topOf(b),
                    height: b.slot == null ? ChartPlan.rest : null,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: EdgeInsets.only(top: b.slot == null ? 0 : 6),
                        child: Text(
                          b.slot == null ? b.label : fmt.bell(b.start),
                          style: b.slot != null && b.slot == now
                              ? style.copyWith(
                                  color: p.ink,
                                  fontWeight: FontWeight.w700,
                                )
                              : style.copyWith(
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PaperPainter extends CustomPainter {
  const _PaperPainter(this.plan, this.today, this.empty, this.colors);

  final ChartPlan plan;
  final int? today;
  final Spot? empty;
  final Palette colors;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    if (today case final today?) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          plan.column(today),
          const Radius.circular(Corners.tile),
        ),
        paint..color = colors.wash,
      );
    }
    for (final s in ChartPlan.spots) {
      final peg = RRect.fromRectAndRadius(
        plan.cell(s),
        const Radius.circular(11.5),
      );
      canvas.drawRRect(
        peg,
        paint..color = s.column == today ? colors.canvas : colors.surface,
      );
    }
    if (empty case final empty?) {
      final outline = Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            plan.cell(empty).deflate(1),
            const Radius.circular(10.5),
          ),
        );
      final pen = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..color = colors.inkFaint;
      for (final metric in outline.computeMetrics()) {
        for (var at = 0.0; at < metric.length; at += 9) {
          canvas.drawPath(metric.extractPath(at, at + 4), pen);
        }
      }
    }
    final line = Paint()
      ..color = colors.line
      ..strokeWidth = 1;
    for (final b in TimetableStore.bells) {
      if (b.kind != PeriodKind.recess && b.kind != PeriodKind.lunch) continue;
      final y = plan.topOf(b) + ChartPlan.rest / 2;
      canvas.drawLine(
        Offset(plan.gutter + 6, y),
        Offset(size.width - 6, y),
        line,
      );
    }
  }

  @override
  bool shouldRepaint(_PaperPainter old) =>
      old.plan != plan ||
      old.today != today ||
      old.empty != empty ||
      old.colors != colors;
}

/// A place on the chart that can be tapped, picked up from and dropped on.
class ChartSpot extends StatelessWidget {
  const ChartSpot({
    super.key,
    required this.spot,
    required this.day,
    required this.lesson,
    required this.byClass,
    required this.child,
    this.shakes = 0,
    this.rise = 0,
    this.solid = 1,
    this.shut = false,
    this.over = false,
    this.picking = false,
    this.onTap,
    this.onPickUp,
    required this.onCarry,
    required this.onLetGo,
    required this.onPutBack,
  });

  final Spot spot;
  final DateTime day;
  final ChartLesson? lesson;
  final bool byClass;

  /// The tile, or null where there is no lesson.
  final Widget? child;
  final int shakes;

  /// How far the tile is off the board, from 0 to 1.
  final double rise;
  final double solid;

  /// The lesson being moved cannot go here.
  final bool shut;

  /// The lesson being carried is above this place.
  final bool over;

  /// Someone is choosing where a lesson should go.
  final bool picking;
  final VoidCallback? onTap;
  final void Function(LongPressStartDetails details)? onPickUp;
  final void Function(Offset finger) onCarry;
  final VoidCallback onLetGo;
  final VoidCallback onPutBack;

  String _describe(BuildContext context) {
    final fmt = context.fmt;
    final period = TimetableStore.periodForSlot(spot.slot);
    final when =
        '${weekdayName(day.weekday)}, '
        '${period.label.toLowerCase()} at ${fmt.minute(period.start)}';
    final lesson = this.lesson;
    if (lesson == null) return 'Nothing, $when';
    final directory = context.read<DirectoryStore>();
    final l = lesson.lesson;
    return [
      DirectoryStore.subject(l.subjectId).name,
      if (byClass)
        directory.classById(l.classId).label
      else if (lesson.day.needsCover)
        'no teacher yet'
      else
        'with ${directory.nameOf(lesson.day.teacherId)}',
      l.room,
      when,
      if (shut) 'cannot swap here',
    ].join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final choosable = picking && !shut;
    if (child == null && !over && !choosable) return const SizedBox.shrink();
    const radius = BorderRadius.all(Radius.circular(11.5));

    Widget body = AnimatedOpacity(
      opacity: shut ? .3 : 1,
      duration: context.motion(Motion.quick),
      child: child ?? const SizedBox.expand(),
    );
    if (over || (child == null && choosable)) {
      body = Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          body,
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: shut
                    ? p.bad
                    : over
                    ? p.accent
                    : p.inkFaint,
                width: over ? 3 : 1.5,
                strokeAlign: BorderSide.strokeAlignOutside,
              ),
            ),
            child: over && shut
                ? Icon(
                    Symbols.block_rounded,
                    color: p.badText,
                    size: 24,
                    weight: 700,
                  )
                : null,
          ),
        ],
      );
    }
    if (rise > 0) {
      // Off the board a tile is a little larger, and has a paper edge that
      // keeps it apart from the tiles it passes over.
      body = Transform.scale(
        scale: 1 + rise * .16,
        child: Transform.rotate(
          angle: rise * -.05,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: p.canvas,
                width: 3 * rise.clamp(0, 1),
                strokeAlign: BorderSide.strokeAlignOutside,
              ),
            ),
            child: body,
          ),
        ),
      );
    }
    if (solid < 1) body = Opacity(opacity: solid, child: body);
    if (onTap != null) {
      body = Pressable(
        onTap: onTap,
        label: _describe(context),
        excludeChildSemantics: true,
        dip: .93,
        radius: 11.5,
        child: body,
      );
    } else {
      body = Semantics(
        label: _describe(context),
        excludeSemantics: true,
        child: body,
      );
    }
    if (onPickUp != null) {
      body = Listener(
        onPointerCancel: (_) => onPutBack(),
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          gestures: {
            LongPressGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<
                  LongPressGestureRecognizer
                >(
                  // Quicker than usual: picking up is the point of this chart.
                  () => LongPressGestureRecognizer(
                    duration: const Duration(milliseconds: 320),
                  ),
                  (r) => r
                    ..onLongPressStart = onPickUp
                    ..onLongPressMoveUpdate = ((d) => onCarry(d.globalPosition))
                    ..onLongPressEnd = ((_) => onLetGo()),
                ),
          },
          child: body,
        ),
      );
    }
    return Shake(trigger: shakes, child: body);
  }
}
