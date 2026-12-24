import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'overview_facts.dart';
import 'steady.dart';

/// How a student is doing: the latest result first, then how it got there, then
/// everything else that counts.
class ProgressPage extends StatelessWidget {
  const ProgressPage({super.key});

  @override
  Widget build(BuildContext context) {
    final student = context.watch<SessionStore>().focusStudent;
    final store = context.watch<ExamStore>();
    final reports = [
      for (final e in store.published)
        if (store.report(student.id, e.id) case final lines
            when lines.isNotEmpty)
          (exam: e, lines: lines),
    ];
    final results = [
      for (final r in reports)
        if (_overBoth(r.lines, reports.last.lines) case final lines
            when lines.isNotEmpty)
          (
            exam: r.exam,
            mine: _mean([for (final l in lines) l.percent]),
            all: _mean([
              for (final l in lines) l.classAverage / l.paper.maxMarks * 100,
            ]),
            lines: r.lines,
          ),
    ];
    final unmarked = [
      if (results.isNotEmpty)
        for (final p in store.unmarked(student.id, results.last.exam.id))
          DirectoryStore.subject(p.subjectId).name,
    ];
    return PageFrame(
      title: Feature.progress.title,
      children: steady(context, [
        if (results.isEmpty)
          const EmptyState(
            title: 'No results yet',
            message:
                'Your first exam results show up here as soon as they are '
                'released.',
            compact: true,
          )
        else ...[
          _Latest(results, unmarked: unmarked),
          if (results.length > 1) _Exams(results, missing: unmarked),
          _Subjects(results),
        ],
        OverviewFacts(student),
      ]),
    );
  }
}

/// One exam. The two overall figures count only subjects the latest exam has a
/// mark for: with one still to come, the result would seem to jump when nothing
/// has changed.
typedef _Result = ({
  Exam exam,
  double mine,
  double all,
  List<ReportLine> lines,
});

/// The lines of [of] in subjects that are in [other] as well.
List<ReportLine> _overBoth(List<ReportLine> of, List<ReportLine> other) {
  final subjects = {for (final l in other) l.paper.subjectId};
  return [
    for (final l in of)
      if (subjects.contains(l.paper.subjectId)) l,
  ];
}

double _mean(List<double> values) =>
    values.reduce((a, b) => a + b) / values.length;

/// `Up 3 points`, `Down 1 point` or `No change`, with what it means in colour
/// and shape.
({String text, IconData icon, Color color}) _moved(Palette p, int by) =>
    switch (by) {
      > 0 => (
        text: 'Up ${Fmt.count(by, 'point')}',
        icon: Symbols.arrow_upward_rounded,
        color: p.goodText,
      ),
      < 0 => (
        text: 'Down ${Fmt.count(-by, 'point')}',
        icon: Symbols.arrow_downward_rounded,
        color: p.badText,
      ),
      _ => (
        text: 'No change',
        icon: Symbols.arrow_forward_rounded,
        color: p.inkSoft,
      ),
    };

class _Latest extends StatelessWidget {
  const _Latest(this.results, {required this.unmarked});

  final List<_Result> results;

  /// Subjects of the latest exam that have no mark yet.
  final List<String> unmarked;

  /// How far the overall result has moved in the subjects both exams have, in
  /// points as they are printed.
  static int _change(_Result now, _Result then) {
    int overall(_Result r, _Result other) =>
        _mean([for (final l in _overBoth(r.lines, other.lines)) l.percent])
            .round();
    return overall(now, then) - overall(then, now);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final (:exam, :mine, :all, lines: _) = results.last;
    final before = results.length > 1 ? results[results.length - 2] : null;
    final moved = before == null
        ? null
        : _moved(p, _change(results.last, before));
    final gap = mine.round() - all.round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${exam.name}, overall', style: type.small),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: CountUp(
                  mine,
                  format: (v) => '${v.round()}%',
                  style: type.figure.copyWith(fontSize: 84, height: 1.05),
                ),
              ),
              if (moved != null)
                Row(
                  children: [
                    Icon(moved.icon, size: 22, weight: 700, color: moved.color),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        '${moved.text} since ${before!.exam.name}',
                        style: type.row.copyWith(color: moved.color),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 3),
              Text(switch (gap) {
                0 => 'The same as the class average',
                > 0 => '${Fmt.count(gap, 'point')} above the class average',
                _ => '${Fmt.count(-gap, 'point')} below the class average',
              }, style: type.body),
              if (unmarked.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    '${Fmt.list(unmarked)} '
                    '${unmarked.length == 1 ? 'has' : 'have'} no mark yet',
                    style: type.small,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AppButton(
          'Open the report card',
          kind: ButtonKind.soft,
          small: true,
          onPressed: () => context.open(Feature.reportCard, arg: exam.id),
        ),
      ],
    );
  }
}

/// Overall result across every released exam, beside the class average.
class _Exams extends StatelessWidget {
  const _Exams(this.results, {required this.missing});

  final List<_Result> results;

  /// Subjects left out of every exam here, because the latest has none.
  final List<String> missing;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final labels = [for (final r in results) r.exam.name];
    // The class goes first, so the student's own line is drawn over it.
    final series = [
      ChartSeries('Class average', [
        for (final r in results) r.all / 100,
      ], color: p.inkFaint),
      ChartSeries('You', [
        for (final r in results) r.mine / 100,
      ], color: p.series.first),
    ];
    // Close enough in to see a few points of difference, in whole tens.
    final all = [
      for (final r in results) ...[r.mine, r.all],
    ];
    final low = (all.reduce(math.min) - 4) ~/ 10 * 10;
    final high = math.min(100, ((all.reduce(math.max) + 4) / 10).ceil() * 10);
    return Padding(
      padding: const EdgeInsets.only(top: 34),
      child: ChartFrame(
        title: 'Exam by exam',
        subtitle: missing.isEmpty ? null : 'Without ${Fmt.list(missing)}',
        labels: labels,
        series: series,
        format: Fmt.percent,
        child: LineChart(
          labels: labels,
          series: series,
          format: Fmt.percent,
          low: math.max(0, low) / 100,
          high: high / 100,
        ),
      ),
    );
  }
}

/// The latest exam by subject, with the biggest change said out loud.
class _Subjects extends StatelessWidget {
  const _Subjects(this.results);

  final List<_Result> results;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final exam = results.last.exam;
    final earlier = {
      if (results.length > 1)
        for (final l in results[results.length - 2].lines)
          l.paper.subjectId: l.percent.round(),
    };
    final lines = [
      for (final l in results.last.lines)
        (
          name: DirectoryStore.subject(l.paper.subjectId).name,
          share: l.percent / 100,
          moved: switch (earlier[l.paper.subjectId]) {
            final then? => l.percent.round() - then,
            null => null,
          },
        ),
    ]..sort((a, b) => b.share.compareTo(a.share));
    final changed = [
      for (final l in lines)
        if ((l.moved ?? 0) != 0) l,
    ]..sort((a, b) => b.moved!.abs().compareTo(a.moved!.abs()));
    final most = changed.firstOrNull;
    final fell = [
      for (final l in changed)
        if (l.moved! < 0 && l != most) l,
    ];
    final moved = most == null ? null : _moved(p, most.moved!);
    return Section(
      title: 'By subject',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (most != null && moved != null)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(
                    moved.icon,
                    size: 21,
                    weight: 700,
                    color: moved.color,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${most.name} changed the most, '
                    '${moved.text.toLowerCase()} since '
                    '${results[results.length - 2].exam.name}.'
                    '${_down([for (final l in fell) (l.name, -l.moved!)])}',
                    style: type.body,
                  ),
                ),
              ],
            ),
          const SizedBox(height: 10),
          RankedBars(
            items: [
              for (final l in lines)
                (
                  switch (l.moved) {
                    null || 0 => l.name,
                    > 0 => '${l.name}, up ${l.moved}',
                    _ => '${l.name}, down ${-l.moved!}',
                  },
                  l.share,
                ),
            ],
            max: 1,
            format: Fmt.percent,
            onTap: (_) => context.open(Feature.reportCard, arg: exam.id),
          ),
        ],
      ),
    );
  }

  /// ` History went down 3 points.`, or nothing when none did.
  static String _down(List<(String, int)> fell) => switch (fell) {
    [] => '',
    [(final name, final by)] => ' $name went down ${Fmt.count(by, 'point')}.',
    _ => ' ${Fmt.list([for (final (name, _) in fell) name])} went down.',
  };
}
