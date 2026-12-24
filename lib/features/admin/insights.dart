import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'findings.dart';
import 'insight_charts.dart';
import 'mini_chart.dart';

/// The questions a principal asks about the school, all answered in one look.
/// Each opens into the chart its answer was read from.
class InsightsPage extends StatelessWidget {
  const InsightsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final today = context.select((SchoolClock c) => c.today);
    final attendance = context.watch<AttendanceStore>();
    final weeks = weeksInSchool(attendance);
    final exams = context.watch<ExamStore>();
    final published = exams.published;
    final latest = published.lastOrNull;
    final classes = latest == null
        ? const <ClassResult>[]
        : classResults(exams, latest.id);
    final grades = gradeResults(exams, published);
    final finance = context.watch<FinanceStore>();
    final fees = feesByMonth(finance);
    final teaching = teachingWeek(
      context.watch<DirectoryStore>(),
      context.watch<TimetableStore>(),
    );

    return PageFrame(
      title: 'Insights',
      subtitle: 'Up to ${context.fmt.weekday(today)}',
      children: [
        Question(
          'Are students coming to school?',
          open: true,
          finding: attendanceFinding(weeks, today),
          mini: MiniChart.lines([
            [for (final w in weeks) w.rate],
          ]),
          chart: () => AttendanceChart(weeks),
        ),
        Question(
          'Which classes are struggling?',
          finding: classFinding(classes),
          mini: MiniChart.ranks([
            [for (final c in classes) c.average],
          ]),
          chart: latest == null ? null : () => ClassChart(latest, classes),
        ),
        Question(
          'Are results improving?',
          finding: resultsFinding(grades, published),
          mini: MiniChart.lines([
            for (final scores in grades.values) scores.nonNulls.toList(),
          ]),
          chart: published.isEmpty
              ? null
              : () => ResultsChart(published, grades),
        ),
        Question(
          'Are fees coming in?',
          finding: feesFinding(finance, attendance.termStart, context.fmt),
          mini: MiniChart.parts([
            [for (final m in fees) m.billed.toDouble()],
            [for (final m in fees) m.paid.toDouble()],
          ]),
          chart: fees.isEmpty ? null : () => FeesChart(fees),
        ),
        Question(
          'How busy are teachers?',
          finding: teachingFinding(teaching),
          mini: MiniChart.ranks([
            [for (final t in teaching) t.lessons.toDouble()],
          ]),
          chart: teaching.isEmpty ? null : () => TeachersChart(teaching),
        ),
      ],
    );
  }
}

/// A question with its answer. Tapping it unfolds the chart, which draws itself
/// as it opens.
class Question extends StatefulWidget {
  const Question(
    this.ask, {
    super.key,
    required this.finding,
    required this.mini,
    required this.chart,
    this.open = false,
  });

  final String ask;
  final Finding finding;
  final Widget mini;

  /// Null when there is nothing to draw yet.
  final Widget Function()? chart;

  /// Whether it is open to begin with.
  final bool open;

  @override
  State<Question> createState() => _QuestionState();
}

class _QuestionState extends State<Question> {
  final _chart = GlobalKey();
  late bool _open = widget.open;

  /// Counts the openings, so that the chart is drawn afresh each time.
  int _times = 0;

  void _toggle() {
    setState(() {
      _open = !_open;
      if (_open) _times++;
    });
    if (_open) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _makeRoom());
    }
  }

  /// Scrolls along with the opening chart when it would end below the screen,
  /// as far as it can go with the question itself still in view.
  void _makeRoom() {
    if (!mounted) return;
    final scroll = Scrollable.of(context);
    final view = scroll.context.findRenderObject()! as RenderBox;
    final chart = _chart.currentContext!.findRenderObject()! as RenderBox;
    final box = context.findRenderObject()! as RenderBox;
    final top = box.localToGlobal(Offset.zero, ancestor: view).dy;
    // The chart has its full size already; only what shows of it still grows.
    final end = top + box.size.height + (context.calm ? 0 : chart.size.height);
    final by = math.min(end - view.size.height, top - 110);
    if (by <= 0) return;
    final to = scroll.position.pixels + by;
    context.calm
        ? scroll.position.jumpTo(to)
        : scroll.position.animateTo(
            to,
            duration: Motion.slow,
            curve: Motion.enter,
          );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final (:answer, :tone, :detail) = widget.finding;
    final chart = widget.chart;
    final head = Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          widget.mini,
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.ask, style: type.row),
                const SizedBox(height: 2),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '$answer. ',
                        style: type.small.copyWith(
                          fontWeight: FontWeight.w700,
                          color: switch (tone) {
                            Tone.good => p.goodText,
                            Tone.warn => p.warnText,
                            Tone.bad => p.badText,
                            _ => p.ink,
                          },
                        ),
                      ),
                      TextSpan(text: detail),
                    ],
                  ),
                  style: type.small,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (chart != null)
            AnimatedRotation(
              turns: _open ? .5 : 0,
              duration: context.motion(Motion.slow),
              curve: Motion.move,
              child: Icon(
                Symbols.expand_more_rounded,
                color: p.inkFaint,
                size: 24,
              ),
            ),
        ],
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: p.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (chart == null)
            MergeSemantics(child: head)
          else
            Semantics(
              expanded: _open,
              child: Pressable(onTap: _toggle, dip: .985, child: head),
            ),
          Unfold(
            open: _open && chart != null,
            child: Padding(
              key: _chart,
              padding: const EdgeInsets.only(bottom: 20),
              child: _open || _times > 0
                  ? KeyedSubtree(key: ValueKey(_times), child: chart!())
                  : const SizedBox.shrink(),
            ),
          ),
        ],
      ),
    );
  }
}
