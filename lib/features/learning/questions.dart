import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'ask.dart';
import 'bubble.dart';
import 'question_page.dart';
import 'question_waiting.dart';

/// Questions between students and teachers, outside class.
class QuestionsPage extends StatelessWidget {
  const QuestionsPage({super.key});

  @override
  Widget build(BuildContext context) =>
      context.watch<SessionStore>().role == Role.teacher
      ? const TeacherQuestions()
      : const StudentQuestions();
}

/// A student's questions, with the ones that have an answer first.
class StudentQuestions extends StatelessWidget {
  const StudentQuestions({super.key});

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().focusStudent;
    final mine = context.watch<LearningStore>().doubts(studentId: me.id);
    final answered = mine.where((d) => d.isAnswered).toList()
      ..sort((a, b) => b.answeredAt!.compareTo(a.answeredAt!));
    final waiting = mine.where((d) => !d.isAnswered).toList();
    return PageFrame(
      title: Feature.questions.title,
      children: [
        const _AskFirst(),
        if (answered.isNotEmpty)
          Section(
            title: 'Answered',
            child: Rows(
              indent: 58,
              children: [for (final d in answered) _Mine(d)],
            ),
          ),
        if (waiting.isNotEmpty)
          Section(
            title: 'Waiting for an answer',
            child: Rows(
              indent: 58,
              children: [for (final d in waiting) _Mine(d)],
            ),
          ),
      ],
    );
  }
}

/// The invitation to ask, as something half said.
class _AskFirst extends StatelessWidget {
  const _AskFirst();

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    void ask() => context.push(const AskPage());
    return SpeakUp(
      child: Pressable(
        onTap: ask,
        label: 'Ask a question',
        excludeChildSemantics: true,
        child: Bubble(
          color: context.colors.wash,
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Stuck on something?', style: type.title),
              const SizedBox(height: 4),
              Text(
                'Your question goes straight to the teacher of that subject.',
                style: type.body.copyWith(color: context.colors.inkSoft),
              ),
              const SizedBox(height: 16),
              AppButton('Ask a question', onPressed: ask),
            ],
          ),
        ),
      ),
    );
  }
}

class _Mine extends StatelessWidget {
  const _Mine(this.doubt);

  final Doubt doubt;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final teacher = context.read<DirectoryStore>().find(doubt.teacherId);
    final name = teacher?.displayName ?? 'Former member';
    final fmt = context.fmt;
    return RowTile(
      leading: Avatar(teacher),
      title: doubt.question,
      subtitleWidget: Padding(
        padding: const EdgeInsets.only(top: 3),
        child: doubt.isAnswered
            ? Text.rich(
                TextSpan(
                  text: '$name: ',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                  children: [
                    TextSpan(
                      text: doubt.answer,
                      style: const TextStyle(fontWeight: FontWeight.w400),
                    ),
                  ],
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: type.small,
              )
            : Text(
                '$name, asked ${fmt.dayInline(doubt.askedAt)}',
                style: type.small,
              ),
      ),
      trailing: doubt.helped
          ? Icon(
              Symbols.thumb_up_rounded,
              size: 21,
              fill: 1,
              color: p.goodText,
              semanticLabel: 'It helped',
            )
          : null,
      onTap: () => context.open(Feature.questions, arg: doubt.id),
    );
  }
}

/// A teacher's questions: the one that has waited longest comes first, and all
/// of them can be answered without leaving the page.
class TeacherQuestions extends StatefulWidget {
  const TeacherQuestions({super.key});

  @override
  State<TeacherQuestions> createState() => _TeacherQuestionsState();
}

class _TeacherQuestionsState extends State<TeacherQuestions> {
  /// Questions answered since the page opened. They keep their place, so the
  /// answer appears where it was written.
  final _here = <String>{};

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().me;
    final all = context.watch<LearningStore>().doubts(teacherId: me.id);
    final waiting =
        all.where((d) => !d.isAnswered || _here.contains(d.id)).toList()
          ..sort((a, b) => a.askedAt.compareTo(b.askedAt));
    final answered =
        all.where((d) => d.isAnswered && !_here.contains(d.id)).toList()
          ..sort((a, b) => b.answeredAt!.compareTo(a.answeredAt!));
    final left = waiting.where((d) => !d.isAnswered).length;
    return PageFrame(
      title: 'Questions',
      subtitle: all.isEmpty
          ? null
          : left == 0
          ? 'Nobody is waiting for an answer'
          : '$left waiting for an answer',
      children: [
        if (all.isEmpty)
          const EmptyState(
            title: 'No questions yet',
            message: 'When a student asks you something, it shows up here.',
            moment: 1.25,
          ),
        for (final d in waiting)
          Padding(
            key: ValueKey(d.id),
            padding: const EdgeInsets.only(top: 10, bottom: 18),
            child: WaitingQuestion(
              d,
              onAnswered: () => setState(() => _here.add(d.id)),
            ),
          ),
        if (answered.isNotEmpty)
          Section(
            title: 'Answered',
            top: waiting.isEmpty ? 6 : 20,
            child: Rows(
              indent: 58,
              children: [for (final d in answered) _Answered(d)],
            ),
          ),
      ],
    );
  }
}

class _Answered extends StatelessWidget {
  const _Answered(this.doubt);

  final Doubt doubt;

  @override
  Widget build(BuildContext context) {
    final student = context.read<DirectoryStore>().find(doubt.studentId);
    return RowTile(
      leading: Avatar(student),
      title: doubt.question,
      subtitle:
          '${student?.firstName ?? 'Former member'}, answered '
          '${context.fmt.dayInline(doubt.answeredAt!)}',
      trailing: doubt.helped
          ? const Tag('Helped', tone: Tone.good, icon: Symbols.thumb_up_rounded)
          : null,
      onTap: () => context.push(QuestionPage(doubt.id)),
    );
  }
}
