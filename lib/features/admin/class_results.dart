import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'findings.dart';
import 'week_owner.dart';

/// Why a class did as it did: its subjects, the students with the lowest marks,
/// and who to talk to.
Future<void> showClassResults(
  BuildContext context,
  Exam exam,
  String classId,
) => showSheet<void>(
  context,
  title: '$classId in the ${exam.name.toLowerCase()}',
  builder: (sheet) => _ClassResults(exam, classId, page: context),
);

class _ClassResults extends StatelessWidget {
  const _ClassResults(this.exam, this.classId, {required this.page});

  final Exam exam;
  final String classId;

  /// The page below, which opens whatever is tapped once the sheet has gone.
  final BuildContext page;

  @override
  Widget build(BuildContext context) {
    final exams = context.watch<ExamStore>();
    final directory = context.watch<DirectoryStore>();
    final teacher = classTeacher(directory, directory.classById(classId));
    final subjects = subjectResults(exams, exam.id, classId);
    final students = [
      for (final s in directory.studentsIn(classId))
        if (exams.overall(s.id, exam.id) case final double score)
          (student: s, score: score),
    ]..sort((a, b) => a.score.compareTo(b.score));

    void go(void Function() open) {
      Navigator.pop(context);
      open();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (subjects.isNotEmpty)
          Text(
            '${subjects.first.name} is their lowest subject, and '
            '${subjects.last.name} their highest.',
            style: context.type.small,
          ),
        const SizedBox(height: 6),
        RankedBars(
          items: [for (final s in subjects) (s.name, s.average)],
          max: 100,
          format: (v) => '${v.round()}%',
        ),
        if (students.isNotEmpty)
          Section(
            title: 'Might need help',
            top: 20,
            child: Rows(
              indent: 58,
              children: [
                for (final (:student, :score) in students.take(3))
                  PersonTile(
                    student,
                    subtitle: '${score.round()}% overall',
                    onTap: () => go(
                      () => page.open(Feature.studentProfile, arg: student.id),
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 18),
        if (teacher != null)
          AppButton(
            'Message ${teacher.displayName}',
            icon: Symbols.chat_bubble_rounded,
            wide: true,
            onPressed: () {
              final thread = context.read<ChatStore>().openWith(
                context.read<SessionStore>().me.id,
                teacher.id,
              );
              go(() => page.open(Feature.chat, arg: thread.id));
            },
          ),
        const SizedBox(height: 6),
        AppButton(
          'See the timetable of $classId',
          kind: ButtonKind.plain,
          wide: true,
          onPressed: () => go(() => page.open(Feature.timetable, arg: classId)),
        ),
      ],
    );
  }
}
