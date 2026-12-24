import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/lessons.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'chart_plan.dart';
import 'week_board.dart';

enum ChartView { day, week }

/// A week of lessons that can be read two ways: a wall chart, or one day as a
/// list.
///
/// Going from one to the other, the tiles of that day travel between their
/// places on the chart and their rows in the list. Pinching does it by hand.
class TimetableChart extends StatefulWidget {
  const TimetableChart({
    super.key,
    required this.days,
    required this.lessonsOn,
    required this.view,
    required this.day,
    required this.onView,
    required this.onDay,
    required this.onTap,
    this.byClass = false,
    this.above = 400,
    this.picked,
    this.refusal,
    this.onMove,
    this.onHover,
  });

  /// Monday to Friday.
  final List<DateTime> days;
  final List<DayLesson> Function(DateTime day) lessonsOn;
  final ChartView view;

  /// The day the list shows.
  final DateTime day;
  final ValueChanged<ChartView> onView;
  final ValueChanged<DateTime> onDay;
  final void Function(ChartLesson lesson) onTap;

  /// Names classes in place of teachers.
  final bool byClass;

  /// How much of the screen everything around the chart takes up.
  final double above;

  /// Passed on to the [WeekBoard] while the timetable is being changed.
  final ChartLesson? picked;
  final String? Function(ChartLesson lesson, Spot to)? refusal;
  final bool Function(ChartLesson lesson, Spot to)? onMove;
  final void Function(ChartLesson? lesson, Spot? over)? onHover;

  @override
  State<TimetableChart> createState() => _TimetableChartState();
}

class _TimetableChartState extends State<TimetableChart>
    with SingleTickerProviderStateMixin {
  /// 0 is the whole week, 1 is one day.
  late final _open = AnimationController(
    vsync: this,
    value: widget.view == ChartView.day ? 1 : 0,
  );
  final _stack = GlobalKey();
  var _marks = const <int, ({Rect rect, double opacity})>{};
  bool _pinching = false;

  bool get _editing => widget.onMove != null;
  int get _column => widget.days.indexWhere((d) => sameDay(d, widget.day));

  @override
  void didUpdateWidget(TimetableChart old) {
    super.didUpdateWidget(old);
    if (old.view != widget.view) _go(widget.view);
  }

  @override
  void dispose() {
    _open.dispose();
    super.dispose();
  }

  void _go(ChartView view) {
    final target = view == ChartView.day ? 1.0 : 0.0;
    if (context.calm) {
      _open.value = target;
      return;
    }
    // The list has to be laid out before the tiles know where to go.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _findMarks();
      final way = (target - _open.value).abs();
      _open.animateTo(target, duration: Motion.scene * (.35 + way * .65));
    });
  }

  /// Reads where each row's subject mark sits. Asking the list itself keeps
  /// this right at any text size.
  void _findMarks() {
    final stack = _stack.currentContext;
    if (stack == null) return;
    final origin = stack.findRenderObject()! as RenderBox;
    final rects = <Rect>[];
    Element? list;
    void findList(Element e) {
      if (e.widget case _DayList(:final day) when sameDay(day, widget.day)) {
        list = e;
      }
      e.visitChildren(findList);
    }

    void findRows(Element e) {
      if (e.widget is SubjectMark) {
        final box = e.renderObject! as RenderBox;
        rects.add(box.localToGlobal(Offset.zero, ancestor: origin) & box.size);
      } else {
        e.visitChildren(findRows);
      }
    }

    stack.visitChildElements(findList);
    list?.visitChildren(findRows);
    final clock = context.read<SchoolClock>();
    final today = sameDay(widget.day, clock.today);
    final lessons = widget.lessonsOn(widget.day);
    if (rects.length != lessons.length) return;
    setState(() {
      _marks = {
        for (final (i, l) in lessons.indexed)
          l.lesson.slot: (
            rect: rects[i],
            // The list fades the lessons that are over.
            opacity: today && l.period.end <= clock.minuteOfDay ? .45 : 1,
          ),
      };
    });
  }

  // Pinching -----------------------------------------------------------------

  void _pinch(ScaleUpdateDetails d, ChartPlan plan) {
    if (d.pointerCount < 2 || _editing) return;
    final week = widget.view == ChartView.week;
    if (!_pinching) {
      if ((d.scale - 1).abs() < .04) return;
      _pinching = true;
      final column = plan.columnAt(d.localFocalPoint.dx);
      if (week && column != null) widget.onDay(widget.days[column]);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _findMarks();
      });
    }
    if (context.calm) return;
    _open.value = week ? (d.scale - 1) / .9 : 1 - (1 - d.scale) / .5;
  }

  void _endPinch(ScaleEndDetails d) {
    if (!_pinching || d.pointerCount > 1) return;
    _pinching = false;
    final week = widget.view == ChartView.week;
    final through =
        context.calm || (week ? _open.value > .3 : _open.value < .7);
    if (!through) return _go(widget.view);
    Haptic.tick(context);
    widget.onView(week ? ChartView.day : ChartView.week);
  }

  void _swipe(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    final next = _column + (v < 0 ? 1 : -1);
    if (v.abs() < 200 || next < 0 || next >= widget.days.length) return;
    Haptic.tick(context);
    widget.onDay(widget.days[next]);
  }

  // Drawing ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // The chart is a picture of the week, so its small print stops growing.
    // The list and what screen readers say carry the same words in full.
    final text = media.textScaler.clamp(maxScaleFactor: 1.3);
    final gutter = text.scale(34) + 4;
    // Tall enough to fill the screen without having to scroll.
    final row = ((media.size.height - widget.above - 44) / 7).clamp(48.0, 70.0);
    final week = widget.view == ChartView.week;
    return LayoutBuilder(
      builder: (context, box) {
        final plan = ChartPlan(
          width: box.maxWidth,
          rowHeight: row * (text.scale(10) / 10 - 1) * .5 + row,
          gutter: gutter,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // In the week the days stand over their columns.
            AnimatedPadding(
              duration: context.motion(Motion.scene),
              curve: Motion.move,
              padding: EdgeInsets.only(left: week ? gutter : 0),
              child: _strip(context, week: week),
            ),
            const SizedBox(height: 10),
            RawGestureDetector(
              gestures: {
                _Pinch: GestureRecognizerFactoryWithHandlers<_Pinch>(
                  _Pinch.new,
                  (r) => r
                    ..onUpdate = ((d) => _pinch(d, plan))
                    ..onEnd = _endPinch,
                ),
              },
              child: AnimatedBuilder(
                animation: _open,
                child: _list(context),
                builder: (context, list) => _both(context, plan, list!),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _strip(BuildContext context, {required bool week}) => AnimatedSwitcher(
    duration: context.motion(Motion.slow),
    child: DayStrip(
      key: ValueKey(week),
      days: widget.days,
      // No day is chosen while the whole week is showing.
      value: week ? DateTime(0) : widget.day,
      onChanged: (d) {
        widget.onDay(d);
        if (week && !_editing) widget.onView(ChartView.day);
      },
    ),
  );

  Widget _both(BuildContext context, ChartPlan plan, Widget list) {
    final open = _open.value;
    return AnimatedSize(
      duration: context.motion(Motion.base),
      curve: Motion.enter,
      alignment: Alignment.topCenter,
      clipBehavior: Clip.none,
      child: Stack(
        key: _stack,
        clipBehavior: Clip.none,
        children: [
          WeekBoard(
            plan: plan,
            days: widget.days,
            lessons: [
              for (final (i, d) in widget.days.indexed)
                for (final l in widget.lessonsOn(d)) ChartLesson(l, column: i),
            ],
            open: open,
            openColumn: _column,
            marks: _marks,
            byClass: widget.byClass,
            onTap: open == 0 ? widget.onTap : null,
            picked: widget.picked,
            refusal: widget.refusal,
            onMove: widget.onMove,
            onHover: widget.onHover,
          ),
          // Laid out even when it is out of sight, so that its rows can be
          // measured before the tiles set off.
          Offstage(
            offstage: open == 0,
            child: IgnorePointer(
              ignoring: open < 1,
              child: Opacity(
                opacity: Curves.easeOut.transform(
                  ((open - .74) / .26).clamp(0, 1),
                ),
                child: list,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(BuildContext context) {
    final clock = context.watch<SchoolClock>();
    final today = sameDay(widget.day, clock.today);
    final lessons = widget.lessonsOn(widget.day);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: _swipe,
      child: _DaySwitch(
        day: widget.day,
        // Out of sight, or on its way in, the day changes at once.
        still: _open.value < 1 || widget.view == ChartView.week,
        child: _DayList(
          widget.day,
          child: lessons.isEmpty
              ? EmptyState(
                  title: 'No lessons on ${weekdayName(widget.day.weekday)}',
                  message: 'The week view shows when the next ones are.',
                  compact: true,
                )
              : DayTimeline(
                  lessons,
                  forTeacher: widget.byClass,
                  isToday: today,
                  onTap: (l) => widget.onTap(ChartLesson(l, column: _column)),
                ),
        ),
      ),
    );
  }
}

/// Marks where one day's list starts, so the chart can find its rows.
class _DayList extends StatelessWidget {
  const _DayList(this.day, {required this.child});

  final DateTime day;
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// Slides one day out and the next one in, in the direction time runs.
class _DaySwitch extends StatefulWidget {
  const _DaySwitch({
    required this.day,
    required this.still,
    required this.child,
  });

  final DateTime day;
  final bool still;
  final Widget child;

  @override
  State<_DaySwitch> createState() => _DaySwitchState();
}

class _DaySwitchState extends State<_DaySwitch> {
  bool _forward = true;

  @override
  void didUpdateWidget(_DaySwitch old) {
    super.didUpdateWidget(old);
    if (old.day != widget.day) _forward = widget.day.isAfter(old.day);
  }

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: widget.still ? Duration.zero : context.motion(Motion.slow),
    reverseDuration: widget.still
        ? Duration.zero
        : context.motion(Motion.quick),
    switchInCurve: Motion.enter,
    switchOutCurve: Motion.exit,
    layoutBuilder: (current, previous) => Stack(
      children: [
        for (final p in previous)
          Positioned(left: 0, right: 0, top: 0, child: p),
        ?current,
      ],
    ),
    transitionBuilder: (child, animation) {
      final entering = child.key == ValueKey(widget.day);
      final side = entering == _forward ? 1.0 : -1.0;
      return FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: animation.drive(
            Tween(begin: Offset(side * .22, 0), end: Offset.zero),
          ),
          child: child,
        ),
      );
    },
    child: KeyedSubtree(key: ValueKey(widget.day), child: widget.child),
  );
}

/// Takes over as soon as a second finger is down, so that the page does not
/// scroll while someone pinches.
class _Pinch extends ScaleGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    if (pointerCount > 1) resolve(GestureDisposition.accepted);
  }
}
