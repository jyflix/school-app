import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'quiz_builder.dart';
import 'quiz_paper.dart';
import 'study_mark.dart';

/// What a class has done with a quiz so far. Only each student's best try
/// counts.
final class QuizStanding {
  QuizStanding(this.quiz, LearningStore learning, DirectoryStore directory)
    : students = directory.studentsIn(quiz.classId) {
    final best = <String, QuizAttempt>{};
    for (final a in learning.attemptsFor(quiz.id)) {
      best.putIfAbsent(a.studentId, () => a);
    }
    tries = [for (final s in students) ?best[s.id]];
  }

  final Quiz quiz;
  final List<Student> students;
  late final List<QuizAttempt> tries;

  int get questions => quiz.questions.length;

  /// Average number of right answers, or null when nobody has tried.
  double? get average => tries.isEmpty
      ? null
      : tries.fold(0, (sum, a) => sum + a.correct) / tries.length;

  List<Student> get missing {
    final done = {for (final a in tries) a.studentId};
    return [
      for (final s in students)
        if (!done.contains(s.id)) s,
    ];
  }

  /// How many students got each score, from none right to all of them.
  List<int> get spread {
    final counts = List.filled(questions + 1, 0);
    for (final a in tries) {
      counts[a.correct.clamp(0, questions)]++;
    }
    return counts;
  }

  /// Share of tries that got a question right.
  double shareRight(int question) => tries.isEmpty
      ? 0
      : tries.where((a) => _answer(a, question) == _key(question)).length /
            tries.length;

  /// The question fewest people got right, or null when none stands out.
  int? get hardest {
    var lowest = 0;
    var highest = 0;
    for (var i = 1; i < questions; i++) {
      if (shareRight(i) < shareRight(lowest)) lowest = i;
      if (shareRight(i) > shareRight(highest)) highest = i;
    }
    return shareRight(lowest) < shareRight(highest) ? lowest : null;
  }

  /// The wrong option chosen most often, and by how many.
  ({int option, int count})? commonMistake(int question) {
    final counts = <int, int>{};
    for (final a in tries) {
      final given = _answer(a, question);
      if (given < 0 || given == _key(question)) continue;
      counts[given] = (counts[given] ?? 0) + 1;
    }
    if (counts.isEmpty) return null;
    final top = counts.entries.reduce((a, b) => b.value > a.value ? b : a);
    return (option: top.key, count: top.value);
  }

  int _key(int question) => quiz.questions[question].answer;

  static int _answer(QuizAttempt a, int question) =>
      question < a.answers.length ? a.answers[question] : -1;
}

/// The quizzes a teacher has given, newest first, and how each is going.
class TeacherQuizzes extends StatelessWidget {
  const TeacherQuizzes({super.key});

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().me;
    final learning = context.watch<LearningStore>();
    final directory = context.watch<DirectoryStore>();
    final quizzes = learning.quizzesFor(teacherId: me.id);
    void create() => context.push(const QuizBuilder());

    return PageFrame(
      title: Feature.quizzes.title,
      bottom: quizzes.isEmpty
          ? null
          : AppButton(
              'New quiz',
              icon: Symbols.add_rounded,
              wide: true,
              onPressed: create,
            ),
      children: [
        if (quizzes.isEmpty)
          EmptyState(
            title: 'No quizzes yet',
            message:
                'Write a few questions and give them to a class. Their '
                'scores show up here.',
            action: 'New quiz',
            onAction: create,
          )
        else
          _Latest(
            QuizStanding(quizzes.first, learning, directory),
            key: ValueKey(quizzes.first.id),
          ),
        if (quizzes.length > 1)
          Section(
            title: 'Earlier',
            child: Rows(
              indent: 60,
              children: [
                for (final q in quizzes.skip(1))
                  _QuizRow(
                    QuizStanding(q, learning, directory),
                    key: ValueKey(q.id),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// How many have tried a quiz, in words.
String _tried(QuizStanding s) => s.tries.isEmpty
    ? 'Nobody has tried it yet'
    : s.missing.isEmpty
    ? 'Everyone has tried it'
    : '${s.tries.length} of ${s.students.length} '
          '${s.tries.length == 1 ? 'has' : 'have'} tried it';

/// The newest quiz, with a place for everyone in the class.
class _Latest extends StatelessWidget {
  const _Latest(this.standing, {super.key});

  final QuizStanding standing;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final quiz = standing.quiz;
    final average = standing.average;
    final room = context.read<DirectoryStore>().classById(quiz.classId);
    return QuizPaper(
      quiz,
      detail: '${room.label}, ${context.fmt.dayInline(quiz.openedOn)}',
      trailing: average == null
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                CountUp(
                  average,
                  style: type.figure.copyWith(fontSize: 38),
                  format: (v) => v.toStringAsFixed(1),
                ),
                Text('of ${standing.questions}', style: type.small),
              ],
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClassSeats(standing.students.length, standing.tries.length),
          const SizedBox(height: 10),
          Text(_tried(standing), style: type.small),
        ],
      ),
    );
  }
}

/// A dot for everyone in a class, filled for those who have done it.
class ClassSeats extends StatelessWidget {
  const ClassSeats(this.all, this.done, {super.key});

  final int all;
  final int done;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return ExcludeSemantics(
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (var i = 0; i < all; i++)
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: i < done ? 1 : 0),
              duration: context.motion(Duration(milliseconds: 360 + i * 45)),
              curve: Interval(i * 45 / (360 + i * 45), 1, curve: Motion.pop),
              builder: (context, t, _) => Container(
                width: 16,
                height: 16,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: p.tint(p.accent, .16),
                ),
                child: Transform.scale(
                  scale: t,
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: p.accent,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _QuizRow extends StatelessWidget {
  const _QuizRow(this.standing, {super.key});

  final QuizStanding standing;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final quiz = standing.quiz;
    final average = standing.average;
    final tried = standing.tries.length;
    final size = standing.students.length;
    final room = context.read<DirectoryStore>().classById(quiz.classId);
    return Pressable(
      onTap: () => context.open(Feature.quizzes, arg: quiz.id),
      dip: .985,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StudyMark(StudyKind.quiz, quiz.subjectId),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(quiz.title, style: type.row),
                  Text(
                    '${room.label}, ${context.fmt.dayInline(quiz.openedOn)}',
                    style: type.small,
                  ),
                  const SizedBox(height: 9),
                  ProgressLine(size == 0 ? 0 : tried / size, height: 6),
                  const SizedBox(height: 6),
                  Text(_tried(standing), style: type.caption),
                ],
              ),
            ),
            if (average != null) ...[
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    Fmt.score(average),
                    style: type.number.copyWith(fontSize: 24),
                  ),
                  Text('of ${standing.questions}', style: type.caption),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
