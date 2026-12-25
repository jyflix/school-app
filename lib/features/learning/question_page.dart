import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'bubble.dart';
import 'question_waiting.dart';
import 'quiz_option.dart';

/// One question and its answer, as the short conversation it is.
class QuestionPage extends StatelessWidget {
  const QuestionPage(this.doubtId, {super.key});

  final String doubtId;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionStore>();
    final teaching = session.role == Role.teacher;
    final learning = context.watch<LearningStore>();
    final doubt = learning.doubt(doubtId);
    // Only the two people in a conversation can open it.
    final mine = teaching
        ? learning.doubts(teacherId: session.me.id).contains(doubt)
        : doubt?.studentId == session.focusStudent.id;
    if (doubt == null || !mine) {
      return PageFrame(
        title: teaching ? 'Questions' : Feature.questions.title,
        children: [
          EmptyState(
            title: 'This question is not here any more',
            message: teaching
                ? 'Another teacher may answer it now, or whoever asked it has '
                      'left the school.'
                : 'It may have been from an earlier year.',
            action: 'See all questions',
            onAction: () => context.open(Feature.questions),
          ),
        ],
      );
    }
    final directory = context.read<DirectoryStore>();
    final subject = DirectoryStore.subject(doubt.subjectId).name;
    if (teaching) {
      return PageFrame(
        title: subject,
        subtitle: 'A question from ${directory.nameOf(doubt.studentId)}',
        children: [
          const SizedBox(height: 8),
          WaitingQuestion(doubt, writing: true),
          if (doubt.helped) const _TheyLikedIt(),
        ],
      );
    }
    return PageFrame(
      title: subject,
      subtitle: 'You and ${directory.nameOf(doubt.teacherId)}',
      children: [_Conversation(doubt)],
    );
  }
}

class _TheyLikedIt extends StatelessWidget {
  const _TheyLikedIt();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(top: 18),
    child: Align(
      alignment: Alignment.centerRight,
      child: Tag(
        'This helped',
        tone: Tone.good,
        icon: Symbols.thumb_up_rounded,
      ),
    ),
  );
}

class _Conversation extends StatelessWidget {
  const _Conversation(this.doubt);

  final Doubt doubt;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final fmt = context.fmt;
    final directory = context.read<DirectoryStore>();
    final me = directory.find(doubt.studentId);
    final teacher = directory.find(doubt.teacherId);
    final name = teacher?.displayName ?? 'Former member';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.only(left: 36),
          child: SpeakUp(
            mine: true,
            child: Bubble(
              mine: true,
              child: Text(
                doubt.question,
                style: type.body.copyWith(fontSize: 17.5, color: p.onAccent),
              ),
            ),
          ),
        ),
        const SizedBox(height: 5),
        _Speaker(
          me,
          name: 'You',
          time: fmt.dayTime(doubt.askedAt),
          right: true,
        ),
        const SizedBox(height: 26),
        Padding(
          padding: const EdgeInsets.only(right: 36),
          child: SpeakUp(
            order: 1,
            child: doubt.isAnswered
                ? Bubble(
                    child: Text(
                      doubt.answer!,
                      style: type.body.copyWith(fontSize: 17.5),
                    ),
                  )
                : Bubble(
                    waiting: true,
                    child: Text(
                      teacher?.active ?? false
                          ? 'No answer yet. You will get a notification when '
                                '$name replies.'
                          : 'No answer yet. $name has left the school, so your '
                                'question goes to whoever teaches '
                                '${DirectoryStore.subject(doubt.subjectId).name} '
                                'next.',
                      style: type.body.copyWith(color: p.inkSoft),
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 5),
        _Speaker(
          teacher,
          name: name,
          time: doubt.answeredAt == null
              ? null
              : fmt.dayTime(doubt.answeredAt!),
        ),
        if (doubt.isAnswered) ...[
          const SizedBox(height: 26),
          Align(alignment: Alignment.centerLeft, child: HelpedButton(doubt)),
        ],
      ],
    );
  }
}

class _Speaker extends StatelessWidget {
  const _Speaker(
    this.person, {
    required this.name,
    required this.time,
    this.right = false,
  });

  final Person? person;
  final String name;
  final String? time;
  final bool right;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final face = Avatar(person, size: 38);
    final words = Flexible(
      child: Column(
        crossAxisAlignment: right
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          Text(name, style: type.label.copyWith(fontSize: 15)),
          if (time case final time?) Text(time, style: type.caption),
        ],
      ),
    );
    return Row(
      mainAxisAlignment: right
          ? MainAxisAlignment.end
          : MainAxisAlignment.start,
      spacing: 10,
      children: right ? [words, face] : [face, words],
    );
  }
}

/// Lets the student tell the teacher that an answer made sense.
class HelpedButton extends StatelessWidget {
  const HelpedButton(this.doubt, {super.key});

  final Doubt doubt;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final on = doubt.helped;
    final ink = on
        ? p.goodText
        : p.isDark
        ? p.ink
        : p.accent;
    return Pressable(
      onTap: () =>
          context.read<LearningStore>().setHelped(doubt.id, helped: !on),
      selected: on,
      radius: 24,
      dip: .94,
      child: AnimatedContainer(
        duration: context.motion(Motion.base),
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsetsDirectional.fromSTEB(16, 9, 20, 9),
        decoration: BoxDecoration(
          color: on ? p.tint(p.good) : p.wash,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                if (on)
                  Positioned.fill(
                    child: Burst(key: ValueKey(doubt.id), reach: 1.3),
                  ),
                AnimatedScale(
                  scale: on ? 1.12 : 1,
                  duration: context.motion(Motion.slow),
                  curve: Motion.pop,
                  child: FillIcon(
                    Symbols.thumb_up_rounded,
                    fill: on ? 1 : 0,
                    size: 23,
                    color: ink,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                'This helped',
                style: context.type.label.copyWith(color: ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
