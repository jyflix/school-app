import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// How far task text starts from the left, past the tick box.
const _indent = 48.0;

/// A task still to do.
///
/// Ticking it draws the tick, strikes the words through, waits a beat, then
/// folds the row up into the line above it.
class TaskRow extends StatefulWidget {
  const TaskRow(
    this.task, {
    super.key,
    required this.line,
    required this.arriving,
    required this.leaving,
    required this.due,
    required this.onTick,
    required this.onTap,
    required this.onDelete,
    required this.onGone,
  });

  final PlannerTask task;

  /// Draws a hairline above, for every row but the first.
  final bool line;

  /// Unfolds into place instead of simply being there.
  final bool arriving;

  /// Ticked, and on its way out.
  final bool leaving;

  /// The day, when the heading does not already say it.
  final String? due;
  final ValueChanged<bool> onTick;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  /// Called when the row has folded away completely.
  final VoidCallback onGone;

  @override
  State<TaskRow> createState() => _TaskRowState();
}

class _TaskRowState extends State<TaskRow> with TickerProviderStateMixin {
  late final _enter = AnimationController(
    vsync: this,
    duration: Motion.slow,
    value: widget.arriving ? 0 : 1,
  );

  /// Tick, strike, a beat, then the fold, all on one clock.
  late final _finish =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1500),
        reverseDuration: Motion.base,
      )..addStatusListener((s) {
        if (s.isCompleted) widget.onGone();
      });

  late final _strike = CurvedAnimation(
    parent: _finish,
    curve: const Interval(.1, .42, curve: Motion.move),
  );
  late final _fold = CurvedAnimation(
    parent: _finish,
    curve: const Interval(.68, 1, curve: Motion.move),
  );

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.arriving) {
      context.calm ? _enter.value = 1 : _enter.forward();
    }
    if (widget.leaving) _finish.forward();
  }

  @override
  void didUpdateWidget(TaskRow old) {
    super.didUpdateWidget(old);
    if (widget.leaving == old.leaving) return;
    widget.leaving ? _finish.forward() : _finish.reverse();
  }

  @override
  void dispose() {
    _strike.dispose();
    _fold.dispose();
    _enter.dispose();
    _finish.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    final row = Dismissible(
      key: ValueKey('swipe-${task.id}'),
      background: const _Bin(end: false),
      secondaryBackground: const _Bin(end: true),
      onDismissed: (_) => widget.onDelete(),
      child: ColoredBox(
        color: context.colors.canvas,
        child: _Line(
          show: widget.line,
          child: Row(
            children: [
              _Box(
                done: widget.leaving,
                title: task.title,
                onTap: () => widget.onTick(!widget.leaving),
              ),
              Expanded(
                child: Pressable(
                  onTap: widget.leaving ? null : widget.onTap,
                  dip: .985,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Row(
                      children: [
                        Expanded(
                          child: AnimatedBuilder(
                            animation: _strike,
                            builder: (context, _) =>
                                StruckText(task.title, struck: _strike.value),
                          ),
                        ),
                        if (widget.due case final due?) ...[
                          const SizedBox(width: 12),
                          Text(due, style: context.type.caption),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return AnimatedBuilder(
      animation: Listenable.merge([_enter, _fold]),
      child: row,
      builder: (context, child) {
        final open = Motion.enter.transform(_enter.value);
        if (open == 1 && _fold.value == 0) return child!;
        // Turning about its top edge, a row looks as tall as the cosine of the
        // angle, so the rows below follow it up without a gap.
        final angle = math.acos((open * (1 - _fold.value)).clamp(0.0, 1.0));
        return ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: math.cos(angle),
            child: Transform(
              alignment: Alignment.topCenter,
              transform: Matrix4.identity()
                ..setEntry(3, 2, .0012)
                ..rotateX(-angle),
              child: Opacity(opacity: math.cos(angle * .8), child: child),
            ),
          ),
        );
      },
    );
  }
}

/// A finished task, kept in case it was ticked by mistake.
class DoneRow extends StatelessWidget {
  const DoneRow(
    this.task, {
    super.key,
    required this.line,
    required this.onUntick,
  });

  final PlannerTask task;
  final bool line;
  final VoidCallback onUntick;

  @override
  Widget build(BuildContext context) => _Line(
    show: line,
    child: Row(
      children: [
        _Box(done: true, title: task.title, onTap: onUntick),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: StruckText(task.title, struck: 1),
          ),
        ),
      ],
    ),
  );
}

/// Homework in the list. It is ticked by handing it in, so it opens instead.
class HomeworkRow extends StatelessWidget {
  const HomeworkRow(
    this.homework, {
    super.key,
    required this.line,
    required this.due,
    required this.onTap,
  });

  final Homework homework;
  final bool line;
  final String due;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final subject = DirectoryStore.subject(homework.subjectId);
    return _Line(
      show: line,
      child: Pressable(
        onTap: onTap,
        dip: .985,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              SizedBox(
                width: _indent,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(start: 2),
                    child: ExcludeSemantics(
                      child: SubjectMark(homework.subjectId, size: 32),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(homework.title, style: context.type.row),
                    Text(
                      '${subject.name} homework, $due',
                      style: context.type.small,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Symbols.chevron_right_rounded,
                size: 22,
                color: context.colors.inkFaint,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The hairline between rows. It belongs to the lower row, so it folds away
/// with it.
class _Line extends StatelessWidget {
  const _Line({required this.show, required this.child});

  final bool show;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Divider(
        height: 1,
        indent: _indent,
        color: show ? context.colors.line : Colors.transparent,
      ),
      child,
    ],
  );
}

class _Box extends StatelessWidget {
  const _Box({required this.done, required this.title, required this.onTap});

  final bool done;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Pressable(
      onTap: onTap,
      selected: done,
      label: done ? '$title, done' : 'Tick off $title',
      excludeChildSemantics: true,
      dip: .84,
      radius: 22,
      child: SizedBox(
        width: _indent,
        height: 48,
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: 4),
            child: AnimatedContainer(
              duration: context.motion(Motion.base),
              curve: Motion.enter,
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: done ? p.accent : p.accent.withValues(alpha: 0),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: done ? p.accent : p.inkFaint,
                  width: 2,
                ),
              ),
              child: Center(
                child: DrawnTick(done: done, size: 22, color: p.onAccent),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Words that a pen line crosses out, one line after another.
class StruckText extends StatelessWidget {
  const StruckText(this.text, {super.key, required this.struck});

  final String text;

  /// 0 is untouched, 1 is fully crossed out.
  final double struck;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final style = context.type.row.copyWith(
      color: Color.lerp(p.ink, p.inkFaint, struck),
    );
    return CustomPaint(
      foregroundPainter: _StrikePainter(
        text: text,
        style: asShown(context, style),
        scaler: MediaQuery.textScalerOf(context),
        direction: Directionality.of(context),
        t: struck,
        color: p.inkFaint,
      ),
      child: Text(text, style: style),
    );
  }
}

class _StrikePainter extends CustomPainter {
  const _StrikePainter({
    required this.text,
    required this.style,
    required this.scaler,
    required this.direction,
    required this.t,
    required this.color,
  });

  final String text;
  final TextStyle style;
  final TextScaler scaler;
  final TextDirection direction;
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (t == 0) return;
    // Laid out again to find where each line of words begins and ends.
    final words = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: direction,
      textScaler: scaler,
    )..layout(maxWidth: size.width);
    final lines = words.computeLineMetrics();
    words.dispose();
    final total = lines.fold(0.0, (sum, l) => sum + l.width);
    var left = total * t;
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (final (i, line) in lines.indexed) {
      if (left <= 0) return;
      final y = line.baseline - line.ascent * .32;
      // A hand never draws quite straight: each line bows a little.
      final bow = i.isEven ? -2.2 : 2.0;
      final path = Path()
        ..moveTo(line.left - 2, y + 1)
        ..quadraticBezierTo(
          line.left + line.width * .5,
          y + bow,
          line.left + line.width + 3,
          y - .6,
        );
      final metric = path.computeMetrics().first;
      final share = (left / line.width).clamp(0.0, 1.0);
      canvas.drawPath(metric.extractPath(0, metric.length * share), pen);
      left -= line.width;
    }
  }

  @override
  bool shouldRepaint(_StrikePainter old) =>
      old.t != t || old.text != text || old.color != color;
}

class _Bin extends StatelessWidget {
  const _Bin({required this.end});

  final bool end;

  @override
  Widget build(BuildContext context) => Align(
    alignment: end
        ? AlignmentDirectional.centerEnd
        : AlignmentDirectional.centerStart,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Icon(Symbols.delete_rounded, color: context.colors.badText),
    ),
  );
}
