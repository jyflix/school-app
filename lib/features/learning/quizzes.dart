import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'quiz_paper.dart';
import 'quiz_report.dart';
import 'quiz_start.dart';
import 'quiz_teacher.dart';
import 'study_mark.dart';

/// Quizzes: the ones to try for a student, the ones they made for a teacher.
class QuizzesPage extends StatelessWidget {
  const QuizzesPage({super.key});

  @override
  Widget build(BuildContext context) =>
      context.watch<SessionStore>().role == Role.teacher
      ? const TeacherQuizzes()
      : const StudentQuizzes();
}

/// One quiz: a start page for students, the results for teachers.
class QuizPage extends StatelessWidget {
  const QuizPage(this.quizId, {super.key});

  final String quizId;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionStore>();
    final learning = context.watch<LearningStore>();
    final teaching = session.role == Role.teacher;
    // A link only opens a quiz that is in this person's own list.
    final quiz =
        (teaching
                ? learning.quizzesFor(teacherId: session.me.id)
                : learning.quizzesFor(classId: session.focusStudent.classId))
            .where((q) => q.id == quizId)
            .firstOrNull;
    if (quiz == null) {
      return PageFrame(
        title: Feature.quizzes.title,
        children: [
          EmptyState(
            title: 'This quiz is not here any more',
            message: 'It may have been taken down.',
            action: 'See all quizzes',
            onAction: () => context.open(Feature.quizzes),
          ),
        ],
      );
    }
    return teaching ? QuizReport(quiz) : QuizStart(quiz);
  }
}

/// A student's quizzes: papers still to try on top, results below.
class StudentQuizzes extends StatelessWidget {
  const StudentQuizzes({super.key});

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().focusStudent;
    final learning = context.watch<LearningStore>();
    final quizzes = learning.quizzesFor(classId: me.classId);
    final fresh = <Quiz>[];
    final tried = <(Quiz, QuizAttempt)>[];
    for (final q in quizzes) {
      final best = learning.bestAttempt(q.id, me.id);
      best == null ? fresh.add(q) : tried.add((q, best));
    }
    // With nothing new to try, the quiz with the most left to win takes the
    // top of the page.
    final again = fresh.isNotEmpty
        ? null
        : (tried.where((t) => t.$2.correct < t.$1.questions.length).toList()
                ..sort((a, b) => _share(a).compareTo(_share(b))))
              .firstOrNull;

    return PageFrame(
      title: Feature.quizzes.title,
      children: [
        if (quizzes.isEmpty)
          const EmptyState(
            title: 'No quizzes yet',
            message: 'When a teacher gives your class one, it shows up here.',
            moment: 1.25,
          ),
        if (fresh.isNotEmpty)
          Section(
            title: 'To try',
            top: 6,
            child: Column(
              spacing: 14,
              children: [for (final q in fresh) _StudentPaper(q)],
            ),
          ),
        if (again case (final quiz, final best)?)
          Section(
            title: 'Worth another go',
            top: 6,
            child: _StudentPaper(quiz, best: best),
          ),
        if (quizzes.isNotEmpty && fresh.isEmpty && again == null)
          const EmptyState(
            title: 'Full marks on every quiz',
            message: 'New ones show up here when a teacher opens them.',
            compact: true,
          ),
        if (tried.isNotEmpty)
          Section(
            title: 'Your best scores',
            child: Rows(
              indent: 60,
              children: [
                for (final (quiz, best) in tried)
                  RowTile(
                    leading: StudyMark(StudyKind.quiz, quiz.subjectId),
                    title: quiz.title,
                    subtitleWidget: Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: AnswerDots(
                        count: quiz.questions.length,
                        results: marksOf(quiz, best.answers),
                        size: 20,
                      ),
                    ),
                    trailing: _Score(best.correct, quiz.questions.length),
                    onTap: () => context.open(Feature.quizzes, arg: quiz.id),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  static double _share((Quiz, QuizAttempt) t) =>
      t.$2.correct / t.$1.questions.length;
}

/// Which answers were right.
List<bool> marksOf(Quiz quiz, List<int> answers) => [
  for (final (i, q) in quiz.questions.indexed)
    i < answers.length && answers[i] == q.answer,
];

class _Score extends StatelessWidget {
  const _Score(this.correct, this.total);

  final int correct;
  final int total;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      text: '$correct',
      children: [
        TextSpan(
          text: ' of $total',
          style: context.type.small.copyWith(color: context.colors.inkFaint),
        ),
      ],
    ),
    style: context.type.number.copyWith(fontSize: 21),
  );
}

class _StudentPaper extends StatelessWidget {
  const _StudentPaper(this.quiz, {this.best});

  final Quiz quiz;
  final QuizAttempt? best;

  @override
  Widget build(BuildContext context) {
    final best = this.best;
    final teacher = context.read<DirectoryStore>().nameOf(quiz.teacherId);
    return QuizPaper(
      quiz,
      detail: best == null
          ? '$teacher opened it ${context.fmt.dayInline(quiz.openedOn)}'
          : 'Your best is ${best.correct} of ${quiz.questions.length}',
      child: AnswerDots(
        count: quiz.questions.length,
        results: best == null ? const [] : marksOf(quiz, best.answers),
      ),
    );
  }
}
