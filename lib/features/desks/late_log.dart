import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'arrival_path.dart';
import 'desk_rows.dart';
import 'late_form.dart';
import 'lateness.dart';

/// Who has come in late today, how it has been going, and who may need a hand.
class LateLogPage extends StatelessWidget {
  const LateLogPage({super.key});

  @override
  Widget build(BuildContext context) {
    final desk = context.watch<FrontDeskStore>();
    final today = context.select((SchoolClock c) => c.today);
    final lates = desk.latesOn(today);
    final returns = desk.returnsOn(today);
    final notYet = nobodyLateYet(context);
    return PageFrame(
      title: Feature.lateLog.title,
      bottom: notYet != null
          ? null
          : AppButton(
              'Log a late arrival',
              icon: Symbols.add_rounded,
              wide: true,
              onPressed: () => logLateArrival(context),
            ),
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 10,
          children: [
            CountUp(lates.length, style: context.type.figure),
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Text(
                lates.isEmpty ? 'late today' : 'late so far today',
                style: context.type.heading,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (notYet != null)
          Text(notYet, style: context.type.body)
        else
          ArrivalPath(lates),
        const SizedBox(height: 10),
        Rows(
          indent: 58,
          children: [for (final l in lates) _Arrival(l, key: ValueKey(l.id))],
        ),
        if (returns.isNotEmpty)
          Section(
            title: 'Back after leaving',
            child: Rows(
              indent: 58,
              children: [
                for (final r in returns) _Return(r, key: ValueKey(r.id)),
              ],
            ),
          ),
        const SizedBox(height: 30),
        const _TwoWeeks(),
        const _LateOften(),
      ],
    );
  }
}

class _Arrival extends StatelessWidget {
  const _Arrival(this.late, {super.key});

  final LateArrival late;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final student = context.watch<DirectoryStore>().student(late.studentId);
    final mark = context.watch<AttendanceStore>().markFor(student.id, late.at);
    return RoomyRow(
      leading: Avatar(student),
      title: student.name,
      subtitle: '${describe(context, student)}. ${late.reason}',
      below: _OnRegister(mark),
      end: Column(
        crossAxisAlignment: hasLargeText(context)
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.end,
        children: [
          Text(fmt.time(late.at), style: context.type.number),
          Text(minutesLate(late.at), style: context.type.caption),
        ],
      ),
      onTap: () => showLateness(context, student),
    );
  }
}

/// Someone who had left today and came in again.
class _Return extends StatelessWidget {
  const _Return(this.back, {super.key});

  final SchoolReturn back;

  @override
  Widget build(BuildContext context) {
    final student = context.watch<DirectoryStore>().student(back.studentId);
    return RoomyRow(
      leading: Avatar(student),
      title: student.name,
      subtitle: describe(context, student),
      end: Text(context.fmt.time(back.at), style: context.type.number),
      onTap: () => showLateness(context, student),
    );
  }
}

/// Whether the class register agrees.
class _OnRegister extends StatelessWidget {
  const _OnRegister(this.mark);

  /// Null when nobody has taken the register yet.
  final AttendanceMark? mark;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final (icon, color, words) = switch (mark) {
      AttendanceMark.late => (
        Symbols.check_circle_rounded,
        p.goodText,
        'Late on the register',
      ),
      null => (Symbols.pending_rounded, p.inkSoft, 'Register not taken yet'),
      final other => (
        Symbols.error_rounded,
        p.warnText,
        'Register says ${other.label.toLowerCase()}',
      ),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 5,
      children: [
        Icon(icon, size: 17, fill: 1, color: color),
        Flexible(
          child: Text(
            words,
            style: context.type.caption.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

class _TwoWeeks extends StatelessWidget {
  const _TwoWeeks();

  @override
  Widget build(BuildContext context) {
    final attendance = context.watch<AttendanceStore>();
    final desk = context.watch<FrontDeskStore>();
    final today = context.select((SchoolClock c) => c.today);
    final fmt = context.fmt;
    final all = attendance.schoolDays(from: addDays(today, -20), to: today);
    final days = all.length > 10 ? all.sublist(all.length - 10) : all;
    double lateOn(DateTime day) {
      if (!sameDay(day, today)) return attendance.onDate(day).late.toDouble();
      // Some registers are still to come, so the log counts as well.
      return {
        for (final l in desk.latesOn(day)) l.studentId,
        for (final c in attendance.directory.classes)
          for (final e in {...?attendance.register(c.id, day)?.marks}.entries)
            if (e.value == AttendanceMark.late) e.key,
      }.length.toDouble();
    }

    final series = [
      ChartSeries('Late', [for (final d in days) lateOn(d)]),
    ];
    String format(double v) => '${v.round()}';
    return ChartFrame(
      title: 'Late arrivals by day',
      subtitle:
          '${fmt.shortDate(days.first)} to ${fmt.shortDate(days.last)}, '
          'whole school',
      labels: [for (final d in days) '${fmt.dayName(d)} ${fmt.shortDate(d)}'],
      series: series,
      format: format,
      child: BarChart(
        labels: [for (final d in days) '${d.day}'],
        series: series,
        format: format,
        // In fours, so the axis never lands on half a student.
        high:
            4.0 *
            (series.single.values.nonNulls.fold(1.0, math.max) / 4).ceil(),
        height: 170,
        highlight: sameDay(days.last, today) ? days.length - 1 : null,
      ),
    );
  }
}

/// The few who have been late most this month.
class _LateOften extends StatelessWidget {
  const _LateOften();

  /// Fewer times than this happens to everyone.
  static const _often = 4;

  @override
  Widget build(BuildContext context) {
    context.watch<AttendanceStore>();
    final often = [
      for (final s in context.watch<DirectoryStore>().students)
        (student: s, times: lateThisMonth(context, s.id)),
    ]..removeWhere((e) => e.times < _often);
    if (often.isEmpty) return const SizedBox.shrink();
    often.sort((a, b) => b.times.compareTo(a.times));
    return Section(
      title: 'Late often this month',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'There may be a reason worth hearing. Open one to reach home or '
            'the class teacher.',
            style: context.type.small,
          ),
          Rows(
            indent: 58,
            children: [
              for (final e in often.take(5))
                RoomyRow(
                  leading: Avatar(e.student),
                  title: e.student.name,
                  subtitle: describe(context, e.student),
                  end: Tag(Fmt.count(e.times, 'time')),
                  onTap: () => showLateness(context, e.student),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
