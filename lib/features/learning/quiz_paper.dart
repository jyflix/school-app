import 'package:material_ui/material_ui.dart';

import '../../app/nav.dart';
import '../../app/subject_tile.dart';
import '../../core/core.dart';
import '../../data/data.dart';

/// About how long a quiz takes, for planning rather than for timing.
String quizLength(Quiz quiz) =>
    Fmt.minutes((quiz.questions.length * quiz.secondsPerQuestion / 60).ceil());

/// A quiz as the paper it would be in class, with its subject across the top.
/// Tapping it opens the quiz.
class QuizPaper extends StatelessWidget {
  const QuizPaper(
    this.quiz, {
    super.key,
    required this.detail,
    required this.child,
    this.trailing,
  });

  final Quiz quiz;

  /// One line under the title.
  final String detail;

  /// What there is to see about it so far.
  final Widget child;

  /// Stands beside the title.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final band = tileLook(quiz.subjectId);
    return Panel(
      outlined: true,
      padding: EdgeInsets.zero,
      onTap: () => context.open(Feature.quizzes, arg: quiz.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: band.fill,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              child: Row(
                children: [
                  Icon(
                    SubjectLook.of(quiz.subjectId).icon,
                    size: 20,
                    color: band.ink,
                    fill: 1,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      DirectoryStore.subject(quiz.subjectId).name,
                      style: type.label.copyWith(color: band.ink, fontSize: 15),
                    ),
                  ),
                  Text(
                    quizLength(quiz),
                    style: type.number.copyWith(
                      color: band.ink,
                      fontSize: 15.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(quiz.title, style: type.title),
                          const SizedBox(height: 2),
                          Text(detail, style: type.small),
                        ],
                      ),
                    ),
                    if (trailing != null) ...[
                      const SizedBox(width: 14),
                      trailing!,
                    ],
                  ],
                ),
                const SizedBox(height: 14),
                child,
              ],
            ),
          ),
        ],
      ),
    );
  }
}
