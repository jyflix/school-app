import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'class_results.dart';
import 'findings.dart';

String _percent(double v) => '${v.round()}%';
String _exact(double v) => '${v.toStringAsFixed(1)}%';

/// How far an axis has to reach to cover [points]. In fours, so that no label
/// lands between two whole numbers and repeats the one before.
double _reach(double points) => 4.0 * math.max(1, (points / 4).ceil());

/// Room for the dot at the end of a line, which the unfolding would cut off.
const _lineEnd = EdgeInsetsDirectional.only(end: 8);

/// Students in school, week by week.
class AttendanceChart extends StatelessWidget {
  const AttendanceChart(this.weeks, {super.key});

  final List<Week> weeks;

  @override
  Widget build(BuildContext context) {
    final monday = schoolWeek(context.fmt.now).first;
    final labels = [
      for (final w in weeks)
        sameDay(w.monday, monday)
            ? 'This week'
            : context.fmt.shortDate(w.monday),
    ];
    final series = [
      ChartSeries('In school', [for (final w in weeks) w.rate * 100]),
    ];
    return _WithLink(
      'See who is away',
      Feature.attendance,
      child: ChartFrame(
        title: 'Students in school, by week',
        labels: labels,
        series: series,
        format: _exact,
        child: Padding(
          padding: _lineEnd,
          child: LineChart(
            labels: labels,
            series: series,
            format: _exact,
            axisFormat: _percent,
            low:
                100 -
                _reach(
                  100 - weeks.map((w) => w.rate * 100).fold(100, math.min),
                ),
            high: 100,
            area: true,
            height: 190,
          ),
        ),
      ),
    );
  }
}

/// Class averages in the latest exam, lowest first.
class ClassChart extends StatelessWidget {
  const ClassChart(this.exam, this.classes, {super.key});

  final Exam exam;
  final List<ClassResult> classes;

  @override
  Widget build(BuildContext context) => ChartFrame(
    title: '${exam.name}, average by class',
    subtitle: 'Lowest first. Tap a class to see why.',
    labels: [for (final c in classes) c.classId],
    series: [
      ChartSeries('Average', [for (final c in classes) c.average]),
    ],
    format: _percent,
    child: RankedBars(
      items: [
        for (final c in classes)
          ('${c.classId}, weakest in ${c.weakest}', c.average),
      ],
      max: 100,
      format: _percent,
      onTap: (i) => showClassResults(context, exam, classes[i].classId),
    ),
  );
}

/// Every grade across the published exams.
class ResultsChart extends StatelessWidget {
  const ResultsChart(this.published, this.grades, {super.key});

  final List<Exam> published;
  final Map<int, List<double?>> grades;

  @override
  Widget build(BuildContext context) {
    final labels = [for (final e in published) e.name];
    final series = [
      for (final MapEntry(key: grade, value: scores) in grades.entries)
        ChartSeries('Grade $grade', scores),
    ];
    final all = [for (final scores in grades.values) ...scores.nonNulls];
    final low = all.fold(100.0, math.min).floorToDouble();
    return _WithLink(
      'See every exam',
      Feature.exams,
      child: ChartFrame(
        title: 'Average in each exam, by grade',
        labels: labels,
        series: series,
        format: _exact,
        child: Padding(
          padding: _lineEnd,
          child: LineChart(
            labels: labels,
            series: series,
            format: _exact,
            axisFormat: _percent,
            low: low,
            high: low + _reach(all.fold(low, math.max) - low),
            height: 210,
          ),
        ),
      ),
    );
  }
}

/// What was billed each month, and how much of it has been paid.
class FeesChart extends StatelessWidget {
  const FeesChart(this.months, {super.key});

  final List<FeeMonth> months;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final fmt = context.fmt;
    final labels = [
      for (final m in months) fmt.month(m.month).split(' ').first,
    ];
    final series = [
      // The same colour, paler: what has been paid is part of what was billed.
      ChartSeries('Billed', [
        for (final m in months) m.billed.toDouble(),
      ], color: Color.lerp(p.canvas, p.series.first, .36)),
      ChartSeries('Paid so far', [
        for (final m in months) m.paid.toDouble(),
      ], color: p.series.first),
    ];
    return _WithLink(
      'Open the money report',
      Feature.financeReport,
      child: ChartFrame(
        title: 'Bills and what has been paid',
        subtitle: 'By the month they were sent',
        labels: labels,
        series: series,
        format: fmt.money,
        child: BarChart(
          labels: labels,
          series: series,
          format: fmt.money,
          axisFormat: fmt.moneyShort,
          height: 210,
        ),
      ),
    );
  }
}

/// Lessons a week for everyone who teaches.
class TeachersChart extends StatelessWidget {
  const TeachersChart(this.week, {super.key});

  final List<TeachingLoad> week;

  @override
  Widget build(BuildContext context) {
    String format(double v) => '${v.round()}';
    return ChartFrame(
      title: 'Lessons a week',
      subtitle: 'Tap someone to see their timetable.',
      labels: [for (final w in week) w.teacher.displayName],
      series: [
        ChartSeries('Lessons', [for (final w in week) w.lessons.toDouble()]),
      ],
      format: format,
      child: RankedBars(
        items: [
          for (final w in week) (w.teacher.displayName, w.lessons.toDouble()),
        ],
        max: TimetableStore.slots * 5,
        format: format,
        onTap: (i) => context.open(Feature.timetable, arg: week[i].teacher.id),
      ),
    );
  }
}

/// A chart, and under it where to go to do something about the answer.
class _WithLink extends StatelessWidget {
  const _WithLink(this.label, this.feature, {required this.child});

  final String label;
  final Feature feature;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        child,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Pressable(
            onTap: () => context.open(feature),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 14, 8, 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      style: context.type.label.copyWith(
                        color: p.accent,
                        fontSize: 15.5,
                      ),
                    ),
                  ),
                  Icon(
                    Symbols.arrow_forward_rounded,
                    color: p.accent,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
