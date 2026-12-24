import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'quiz_run.dart';
import 'quiz_teacher.dart';

/// How a class did in one quiz: the average, the spread of scores, and the
/// question to go over again.
class QuizReport extends StatelessWidget {
  const QuizReport(this.quiz, {super.key});

  final Quiz quiz;

  @override
  Widget build(BuildContext context) {
    final standing = QuizStanding(
      quiz,
      context.watch<LearningStore>(),
      context.watch<DirectoryStore>(),
    );
    final room = context.read<DirectoryStore>().classById(quiz.classId).label;
    final subject = DirectoryStore.subject(quiz.subjectId).name;
    final hardest = standing.hardest;
    final missing = standing.missing;
    return PageFrame(
      title: quiz.title,
      subtitle:
          '$room $subject, opened '
          '${context.fmt.dayInline(quiz.openedOn)}',
      children: [
        if (standing.tries.isEmpty)
          Panel(
            child: EmptyState(
              title: 'Nobody has tried it yet',
              message: 'Scores show up here as $room finish it.',
              compact: true,
            ),
          )
        else ...[
          _Average(standing),
          Padding(
            padding: const EdgeInsets.only(top: 26),
            child: _Spread(standing),
          ),
        ],
        if (hardest != null)
          Section(
            title: 'Hardest question',
            child: _Hardest(standing, hardest),
          ),
        Section(
          title: 'Questions',
          action: 'Try it yourself',
          onAction: () => context.push(QuizRun(quiz, practice: true)),
          child: Rows(
            children: [
              for (var i = 0; i < standing.questions; i++)
                _QuestionRow(standing, i),
            ],
          ),
        ),
        if (standing.tries.isNotEmpty && missing.isNotEmpty)
          Section(
            title: 'Not tried it yet',
            child: Rows(
              indent: 58,
              children: [
                for (final s in missing)
                  PersonTile(s, subtitle: 'Roll number ${s.roll}'),
              ],
            ),
          ),
      ],
    );
  }
}

class _Average extends StatelessWidget {
  const _Average(this.standing);

  final QuizStanding standing;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final p = context.colors;
    final average = standing.average!;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              CountUp(
                average,
                style: type.figure.copyWith(fontSize: 64),
                format: (v) => v.toStringAsFixed(1),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'of ${standing.questions} on average',
                  style: type.heading.copyWith(color: p.inkSoft),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            standing.missing.isEmpty
                ? 'Everyone in the class has tried it'
                : '${standing.tries.length} of ${standing.students.length} '
                      'have tried it',
            style: type.small,
          ),
        ],
      ),
    );
  }
}

/// How many students got each score.
class _Spread extends StatelessWidget {
  const _Spread(this.standing);

  final QuizStanding standing;

  @override
  Widget build(BuildContext context) {
    final spread = standing.spread;
    final labels = [for (var i = 0; i < spread.length; i++) '$i'];
    final series = [
      ChartSeries('Students', [
        for (final n in spread) n.toDouble(),
      ], color: context.colors.accent),
    ];
    String format(double v) => Fmt.count(v.round(), 'student');
    return ChartFrame(
      title: 'Scores',
      subtitle: 'Students for each number of right answers',
      labels: labels,
      series: series,
      format: format,
      child: BarChart(
        labels: labels,
        series: series,
        format: format,
        axisFormat: (v) => '${v.round()}',
        // In fours, so the axis never lands on half a student.
        high: math.max(1, (spread.reduce(math.max) / 4).ceil()) * 4,
        height: 180,
        low: 0,
      ),
    );
  }
}

class _Hardest extends StatelessWidget {
  const _Hardest(this.standing, this.index);

  final QuizStanding standing;
  final int index;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final p = context.colors;
    final q = standing.quiz.questions[index];
    final right = (standing.shareRight(index) * standing.tries.length).round();
    final mistake = standing.commonMistake(index);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(q.prompt, style: type.heading),
          const SizedBox(height: 14),
          ProgressLine(standing.shareRight(index), height: 12),
          const SizedBox(height: 8),
          Text(
            '$right of ${standing.tries.length} got it right',
            style: type.row,
          ),
          if (mistake != null) ...[
            const SizedBox(height: 2),
            Text(
              '${mistake.count} chose “${q.options[mistake.option]}”. '
              'The answer is “${q.options[q.answer]}”.',
              style: type.small.copyWith(color: p.inkSoft),
            ),
          ],
        ],
      ),
    );
  }
}

class _QuestionRow extends StatelessWidget {
  const _QuestionRow(this.standing, this.index);

  final QuizStanding standing;
  final int index;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final p = context.colors;
    final q = standing.quiz.questions[index];
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: MediaQuery.textScalerOf(context).scale(26),
              child: Text(
                '${index + 1}',
                style: type.number.copyWith(color: p.inkFaint),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(q.prompt, style: type.row),
                  const SizedBox(height: 3),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 1.5),
                        child: Icon(
                          Symbols.check_rounded,
                          size: 18,
                          color: p.goodText,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(q.options[q.answer], style: type.small),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (standing.tries.isNotEmpty) ...[
              const SizedBox(width: 12),
              Text(Fmt.percent(standing.shareRight(index)), style: type.number),
            ],
          ],
        ),
      ),
    );
  }
}
