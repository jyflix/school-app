import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'quiz_paper.dart';
import 'quiz_result.dart';
import 'quiz_run.dart';
import 'quizzes.dart';
import 'study_mark.dart';

/// What a student sees before a quiz: how long it is, how it works and how
/// they have done so far.
class QuizStart extends StatelessWidget {
  const QuizStart(this.quiz, {super.key});

  final Quiz quiz;

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().focusStudent;
    final learning = context.watch<LearningStore>();
    final type = context.type;
    final p = context.colors;
    final count = quiz.questions.length;
    final best = learning.bestAttempt(quiz.id, me.id);
    final tries =
        learning.attemptsBy(me.id).where((a) => a.quizId == quiz.id).toList()
          ..sort((a, b) => b.finishedAt.compareTo(a.finishedAt));
    final teacher = context.read<DirectoryStore>().nameOf(quiz.teacherId);
    final subject = DirectoryStore.subject(quiz.subjectId).name;

    return PageFrame(
      title: quiz.title,
      subtitle: '$subject, from $teacher',
      bottom: AppButton(
        best == null ? 'Start' : 'Try again',
        wide: true,
        icon: best == null
            ? Symbols.play_arrow_rounded
            : Symbols.replay_rounded,
        onPressed: () => context.push(QuizRun(quiz)),
      ),
      children: [
        Panel(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                best == null ? 'Not tried yet' : 'Your best so far',
                style: type.small,
              ),
              const SizedBox(height: 4),
              Text.rich(
                TextSpan(
                  text: best == null ? '$count' : '${best.correct}',
                  children: [
                    TextSpan(
                      text: best == null
                          ? ' ${count == 1 ? 'question' : 'questions'}'
                          : ' of $count',
                      style: type.title.copyWith(color: p.inkSoft),
                    ),
                  ],
                ),
                style: type.figure.copyWith(fontSize: 56),
              ),
              const SizedBox(height: 14),
              AnswerDots(
                count: count,
                results: best == null ? const [] : marksOf(quiz, best.answers),
                size: 32,
              ),
            ],
          ),
        ),
        Section(
          title: 'How it works',
          child: Rows(
            indent: 40,
            children: [
              _Rule(
                Symbols.timer_rounded,
                '${quiz.secondsPerQuestion} seconds for each question, so '
                'about ${quizLength(quiz)} in all',
              ),
              const _Rule(
                Symbols.touch_app_rounded,
                'Your first answer counts, and you see at once if it is right',
              ),
              const _Rule(
                Symbols.hourglass_bottom_rounded,
                'If the time runs out, that question counts as wrong',
              ),
            ],
          ),
        ),
        if (tries.isNotEmpty)
          Section(
            title: tries.length == 1 ? 'Your last try' : 'Your tries',
            child: Rows(
              children: [
                for (final a in tries.take(6))
                  RowTile(
                    title: '${a.correct} of $count right',
                    subtitle: context.fmt.dayTime(a.finishedAt),
                    onTap: () => context.push(QuizLookBack(quiz, a)),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 11),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 24, color: context.colors.accent, fill: 1),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            text,
            style: context.type.small.copyWith(color: context.colors.ink),
          ),
        ),
      ],
    ),
  );
}
