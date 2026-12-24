import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// Picks the minute a child leaves, on a picture of their school day. Drag the
/// door along the lessons, step with the buttons, or tap the time to type it.
class LeavingTime extends StatefulWidget {
  const LeavingTime({
    super.key,
    required this.lessons,
    required this.value,
    required this.earliest,
    required this.onChanged,
  });

  final List<DayLesson> lessons;

  /// Minutes after midnight.
  final int value;

  /// The first minute that can still be chosen: the start of school, or now.
  final int earliest;
  final ValueChanged<int> onChanged;

  static const step = 5;

  @override
  State<LeavingTime> createState() => _LeavingTimeState();
}

class _LeavingTimeState extends State<LeavingTime> {
  static const _start = TimetableStore.dayStart;
  static const _end = TimetableStore.dayEnd;

  bool _dragging = false;

  /// Lessons that begin before they leave and those they will miss.
  bool _misses(int start) => start >= widget.value;

  int _snap(double minute) {
    final snapped = (minute / LeavingTime.step).round() * LeavingTime.step;
    return snapped.clamp(widget.earliest, _end).toInt();
  }

  void _moveTo(double x, double width) {
    final next = _snap(_start + (x / width).clamp(0.0, 1.0) * (_end - _start));
    if (next == widget.value) return;
    final edges = widget.lessons.map((l) => l.period.start);
    final low = math.min(next, widget.value);
    final high = math.max(next, widget.value);
    if (edges.any((e) => e > low && e <= high)) Haptic.tick(context);
    widget.onChanged(next);
  }

  void _stepBy(int minutes) =>
      widget.onChanged(_snap((widget.value + minutes).toDouble()));

  Future<void> _type() async {
    final at = widget.value;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: at ~/ 60, minute: at % 60),
    );
    if (picked != null) widget.onChanged(picked.hour * 60 + picked.minute);
  }

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final p = context.colors;
    final value = widget.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            RoundButton(
              icon: Symbols.remove_rounded,
              label: 'Five minutes earlier',
              background: p.surface,
              onTap: value - LeavingTime.step < widget.earliest
                  ? null
                  : () => _stepBy(-LeavingTime.step),
            ),
            Expanded(
              child: Pressable(
                onTap: _type,
                label:
                    'Leaving at ${context.fmt.minute(value)}. '
                    'Tap to type a time',
                excludeChildSemantics: true,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(context.fmt.minute(value), style: type.figure),
                ),
              ),
            ),
            RoundButton(
              icon: Symbols.add_rounded,
              label: 'Five minutes later',
              background: p.surface,
              onTap: value + LeavingTime.step > _end
                  ? null
                  : () => _stepBy(LeavingTime.step),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Semantics(
          slider: true,
          label: 'Time they leave',
          value: context.fmt.minute(value),
          increasedValue: context.fmt.minute(value + LeavingTime.step),
          decreasedValue: context.fmt.minute(value - LeavingTime.step),
          onIncrease: () => _stepBy(LeavingTime.step),
          onDecrease: () => _stepBy(-LeavingTime.step),
          child: LayoutBuilder(
            builder: (context, box) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => _moveTo(d.localPosition.dx, box.maxWidth),
              onHorizontalDragStart: (d) {
                setState(() => _dragging = true);
                _moveTo(d.localPosition.dx, box.maxWidth);
              },
              onHorizontalDragUpdate: (d) =>
                  _moveTo(d.localPosition.dx, box.maxWidth),
              onHorizontalDragEnd: (_) => setState(() => _dragging = false),
              onHorizontalDragCancel: () => setState(() => _dragging = false),
              child: _bar(context, box.maxWidth),
            ),
          ),
        ),
        const SizedBox(height: 10),
        _Missed(
          [
            for (final l in widget.lessons)
              if (_misses(l.period.start)) l,
          ],
          halfway: widget.lessons
              .where((l) => l.period.contains(value) && l.period.start != value)
              .firstOrNull,
        ),
      ],
    );
  }

  Widget _bar(BuildContext context, double width) {
    final p = context.colors;
    double at(num minute) => (minute - _start) / (_end - _start) * width;
    final x = at(widget.value.clamp(_start, _end));
    return SizedBox(
      height: 66,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final b in TimetableStore.bells)
            Positioned(
              left: at(b.start) + 1.5,
              width: at(b.end) - at(b.start) - 3,
              top: b.kind == PeriodKind.lesson ? 12 : 22,
              height: b.kind == PeriodKind.lesson ? 42 : 22,
              child: _block(context, b),
            ),
          if (widget.earliest > _start)
            // What has already happened cannot be chosen.
            Positioned(
              left: 0,
              width: at(widget.earliest),
              top: 12,
              height: 42,
              child: ColoredBox(color: p.canvas.withValues(alpha: .62)),
            ),
          if (widget.earliest > _start)
            Positioned(
              left: at(widget.earliest) - 4,
              top: 2,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: p.sun, shape: BoxShape.circle),
              ),
            ),
          AnimatedPositioned(
            duration: _dragging ? Duration.zero : context.motion(Motion.quick),
            curve: Motion.enter,
            left: x - 22,
            top: 0,
            width: 44,
            height: 66,
            child: _Door(dragging: _dragging),
          ),
        ],
      ),
    );
  }

  Widget _block(BuildContext context, Period b) {
    final p = context.colors;
    final lesson = widget.lessons
        .where((l) => l.period.slot == b.slot && b.slot != null)
        .firstOrNull;
    final gone = _misses(b.start);
    if (lesson == null) {
      return AnimatedContainer(
        duration: context.motion(Motion.base),
        decoration: BoxDecoration(
          color: gone ? p.surface : p.wash,
          borderRadius: BorderRadius.circular(6),
        ),
      );
    }
    final look = SubjectLook.of(lesson.lesson.subjectId);
    return AnimatedContainer(
      duration: context.motion(Motion.base),
      curve: Motion.enter,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: gone ? p.surface : look.color,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Icon(
        look.icon,
        size: 20,
        fill: 1,
        color: gone
            ? p.inkFaint
            : look.color.computeLuminance() > .34
            ? const Color(0xFF14171F)
            : Colors.white,
      ),
    );
  }
}

/// The handle: a line across the day with a door at its foot.
class _Door extends StatelessWidget {
  const _Door({required this.dragging});

  final bool dragging;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Stack(
      alignment: Alignment.topCenter,
      clipBehavior: Clip.none,
      children: [
        Positioned(
          top: 6,
          bottom: 14,
          child: Container(
            width: 8,
            decoration: BoxDecoration(
              color: p.canvas,
              borderRadius: BorderRadius.circular(4),
            ),
            alignment: Alignment.center,
            child: Container(width: 4, color: p.ink),
          ),
        ),
        Positioned(
          bottom: -8,
          child: AnimatedScale(
            scale: dragging && !context.calm ? 1.18 : 1,
            duration: Motion.quick,
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: p.ink,
                shape: BoxShape.circle,
                border: Border.all(color: p.canvas, width: 3),
              ),
              child: Icon(
                Symbols.door_open_rounded,
                size: 18,
                fill: 1,
                color: p.canvas,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Says in words what leaving then costs.
class _Missed extends StatelessWidget {
  const _Missed(this.missed, {required this.halfway});

  final List<DayLesson> missed;

  /// The lesson they walk out of, when they do not leave at a bell.
  final DayLesson? halfway;

  @override
  Widget build(BuildContext context) {
    String name(DayLesson l) => DirectoryStore.subject(l.lesson.subjectId).name;
    final all = [
      if (halfway case final h?) 'part of ${name(h)}',
      for (final l in missed) name(l),
    ];
    final text = all.isEmpty
        ? 'Misses nothing'
        : context.largeText && all.length > 3
        ? 'Misses ${Fmt.count(all.length, 'lesson')}'
        : 'Misses ${Fmt.list(all)}';
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(text, textAlign: TextAlign.center, style: context.type.small),
    );
  }
}
