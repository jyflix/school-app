import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'ask_row.dart';
import 'attendance_class.dart';
import 'attendance_facts.dart';
import 'school_building.dart';
import 'steady.dart';

/// The whole school today, and whether that is normal.
class SchoolAttendance extends StatelessWidget {
  const SchoolAttendance({super.key});

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final attendance = context.watch<AttendanceStore>();
    final directory = context.watch<DirectoryStore>();
    final classes = directory.classes;
    final today = context.select((SchoolClock c) => c.today);
    final sum = attendance.onDate(today);
    final taken = attendance.registersTaken(today);
    final everyone = directory.students.length;
    final waiting = [
      for (final c in classes)
        if (attendance.register(c.id, today) == null) c,
    ];
    return PageFrame(
      title: Feature.attendance.title,
      children: steady(context, [
        if (!isSchoolDay(today))
          const EmptyState(
            title: 'No school today',
            message: 'Registers start again on the next school day.',
            compact: true,
            moment: 1.25,
          )
        else ...[
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CountUp(
                  sum.present + sum.late,
                  style: type.figure.copyWith(fontSize: 72, height: 1.05),
                ),
                Text(
                  waiting.isEmpty
                      ? 'of ${Fmt.count(everyone, 'student')} in school today'
                      : 'of ${Fmt.count(everyone, 'student')} in school so far',
                  style: type.body,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SchoolBuilding(
            windows: [
              for (final c in classes)
                (
                  id: c.id,
                  label: c.label,
                  size: directory.studentsIn(c.id).length,
                  there: switch (attendance.onDate(today, classId: c.id)) {
                    final s when s.days > 0 => s.present + s.late,
                    _ => null,
                  },
                ),
            ],
            onTap: (id) => openClass(context, id),
          ),
          const SizedBox(height: 10),
          Text(
            'A window lights up when that class has taken its register. '
            'Tap one to look inside.',
            style: type.caption,
          ),
          _Registers(total: classes.length, taken: taken, waiting: waiting),
          const SizedBox(height: 22),
          MarkShare(sum, unknown: everyone - sum.days),
        ],
        _FourWeeks(today: today),
        _ByClass(today: today),
      ]),
    );
  }
}

/// Opens one class's attendance.
void openClass(BuildContext context, String classId) => context.push<void>(
  ClassAttendance(classId: classId),
  name: Feature.attendance.name,
);

/// Which classes have taken the register, and who to ask about the others.
class _Registers extends StatelessWidget {
  const _Registers({
    required this.total,
    required this.taken,
    required this.waiting,
  });

  final int total;
  final int taken;
  final List<SchoolClass> waiting;

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<DirectoryStore>();
    return Section(
      title: '$taken of ${Fmt.count(total, 'register')} taken',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (waiting.isEmpty)
            const Note(
              'Every class has taken its register.',
              icon: Symbols.check_circle_rounded,
              tone: Tone.good,
            ),
          for (final c in waiting)
            if (directory.staff(c.homeroomTeacherId) case final teacher)
              AskRow(
                person: teacher.active ? teacher : null,
                title: c.label,
                subtitle: teacher.active
                    ? 'Waiting for ${teacher.displayName}'
                    : 'No class teacher',
              ),
        ],
      ),
    );
  }
}

/// The share of students in school on each of the last twenty school days.
class _FourWeeks extends StatelessWidget {
  const _FourWeeks({required this.today});

  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final attendance = context.watch<AttendanceStore>();
    final days = [
      for (final d in attendance.schoolDays(from: addDays(today, -27)))
        if (attendance.onDate(d) case final sum when sum.days > 0)
          (date: d, rate: sum.rate),
    ];
    if (days.length < 2) return const SizedBox.shrink();
    final labels = [for (final d in days) context.fmt.shortDate(d.date)];
    final series = [
      ChartSeries('In school', [for (final d in days) d.rate]),
    ];
    final average = days.fold(0.0, (sum, d) => sum + d.rate) / days.length;
    return Padding(
      padding: const EdgeInsets.only(top: 34),
      child: ChartFrame(
        title: 'The last four weeks',
        subtitle: 'In school on an average day: ${Fmt.percent(average)}',
        labels: labels,
        series: series,
        format: Fmt.percent,
        child: LineChart(
          labels: labels,
          series: series,
          format: Fmt.percent,
          low: .8,
          high: 1,
          height: 190,
          area: true,
        ),
      ),
    );
  }
}

enum _Span { today, term }

/// Each class as a bar, for today or for the term so far.
class _ByClass extends StatefulWidget {
  const _ByClass({required this.today});

  final DateTime today;

  @override
  State<_ByClass> createState() => _ByClassState();
}

class _ByClassState extends State<_ByClass> {
  _Span _span = _Span.term;

  @override
  Widget build(BuildContext context) {
    final attendance = context.watch<AttendanceStore>();
    double? rate(String classId) {
      var days = 0, there = 0;
      for (final d
          in _span == _Span.today ? [widget.today] : attendance.schoolDays()) {
        final sum = attendance.onDate(d, classId: classId);
        days += sum.days;
        there += sum.present + sum.late;
      }
      return days == 0 ? null : there / days;
    }

    final classes = [
      for (final c in context.watch<DirectoryStore>().classes)
        if (rate(c.id) case final r?) (id: c.id, label: c.label, rate: r),
    ]..sort((a, b) => b.rate.compareTo(a.rate));
    return Section(
      title: 'By class',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Segments(
            options: const [(_Span.term, 'This term'), (_Span.today, 'Today')],
            value: _span,
            onChanged: (v) => setState(() => _span = v),
          ),
          const SizedBox(height: 12),
          if (classes.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'No registers to show for today yet.',
                style: context.type.small,
              ),
            )
          else
            RankedBars(
              items: [for (final c in classes) (c.label, c.rate)],
              max: 1,
              format: Fmt.percent,
              onTap: (i) => openClass(context, classes[i].id),
            ),
        ],
      ),
    );
  }
}
