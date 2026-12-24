import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'bits.dart';
import 'class_tray.dart';
import 'marked_sheet.dart';

/// One homework from the teacher's side: who has handed it in, who has marks,
/// and who still needs a nudge.
class SetDetail extends StatelessWidget {
  const SetDetail(this.homeworkId, {super.key});

  final String homeworkId;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<HomeworkStore>();
    final homework = store.find(homeworkId);
    if (homework == null) {
      return const GonePage(
        Feature.homework,
        title: 'That homework is gone',
        message: 'Everything you have set is under Homework.',
      );
    }
    final students = context.watch<DirectoryStore>().studentsIn(
      homework.classId,
    );
    final names = shortNames(students);
    final own = context.watch<SessionStore>().me.id == homework.teacherId;
    final missing = <Student>[];
    final waiting = <(Student, Submission)>[];
    final marked = <(Student, Submission)>[];
    for (final s in students) {
      switch (store.submission(homeworkId, s.id)) {
        case final work? when work.state == SubmissionState.submitted:
          waiting.add((s, work));
        case final work? when work.state == SubmissionState.returned:
          marked.add((s, work));
        case _:
          missing.add(s);
      }
    }
    waiting.sort((a, b) => a.$2.submittedAt!.compareTo(b.$2.submittedAt!));
    final handedIn = waiting.length + marked.length;
    final subject = DirectoryStore.subject(homework.subjectId).name;

    return PageFrame(
      title: homework.title,
      subtitle: 'Grade ${homework.classId}, $subject',
      bottom: own && waiting.isNotEmpty
          ? AppButton(
              'Mark ${Fmt.count(waiting.length, 'piece')}',
              wide: true,
              icon: Symbols.stylus_note_rounded,
              onPressed: () => context.open(Feature.marking, arg: homeworkId),
            )
          : null,
      children: [
        _Count(
          handedIn: handedIn,
          size: students.length,
          marked: marked.length,
        ),
        Padding(
          padding: const EdgeInsets.only(top: 18),
          child: ClassTray([
            for (final _ in marked) TrayPlace.marked,
            for (final _ in waiting) TrayPlace.waiting,
            for (final _ in missing) TrayPlace.missing,
          ]),
        ),
        if (missing.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 24),
            child: Note(
              'Everyone has handed it in.',
              icon: Symbols.check_circle_rounded,
              tone: Tone.good,
            ),
          )
        else
          Section(
            title: 'Not handed in',
            child: _Missing(
              homework: homework,
              missing: missing,
              names: names,
              own: own,
            ),
          ),
        if (waiting.isEmpty)
          const SizedBox.shrink()
        else
          Section(
            title: 'To mark',
            child: Rows(
              indent: 56,
              children: [
                for (final (student, work) in waiting)
                  RowTile(
                    leading: Avatar(student, size: 42),
                    title: student.name,
                    subtitle: context.fmt.dayTime(work.submittedAt!),
                    trailing: work.submittedAt!.isAfter(homework.dueOn)
                        ? const Tag(
                            'Late',
                            icon: Symbols.schedule_rounded,
                            tone: Tone.warn,
                          )
                        : null,
                    onTap: own
                        ? () => context.open(
                            Feature.marking,
                            arg: '$homeworkId/${student.id}',
                          )
                        : null,
                  ),
              ],
            ),
          ),
        if (marked.isEmpty)
          const SizedBox.shrink()
        else
          Section(
            title: 'Marked',
            child: Rows(
              indent: 56,
              children: [
                for (final (student, work) in marked)
                  RowTile(
                    leading: Avatar(student, size: 42),
                    title: student.name,
                    subtitle: work.comment.isEmpty ? null : work.comment,
                    trailing: RingedScore(work.score ?? 0, homework.points),
                    onTap: () => context.open(
                      Feature.marking,
                      arg: '$homeworkId/${student.id}',
                    ),
                  ),
              ],
            ),
          ),
        Section(
          title: 'The task',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TaskFacts(homework, settled: true),
              const SizedBox(height: 14),
              Text(homework.brief, style: context.type.body),
            ],
          ),
        ),
      ],
    );
  }
}

/// How many are in, as the first thing on the page.
class _Count extends StatelessWidget {
  const _Count({
    required this.handedIn,
    required this.size,
    required this.marked,
  });

  final int handedIn;
  final int size;
  final int marked;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    return Semantics(
      label: '$handedIn of $size handed in, $marked marked',
      excludeSemantics: true,
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.end,
        spacing: 10,
        children: [
          CountUp(handedIn, style: type.figure.copyWith(fontSize: 54)),
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              [
                'of $size handed in',
                if (marked > 0) '$marked marked',
              ].join(', '),
              style: type.row.copyWith(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

/// Who has not handed it in, and a button to nudge them all.
class _Missing extends StatelessWidget {
  const _Missing({
    required this.homework,
    required this.missing,
    required this.names,
    required this.own,
  });

  final Homework homework;
  final List<Student> missing;
  final Map<String, String> names;
  final bool own;

  void _remind(BuildContext context) {
    context.read<HomeworkStore>().nudge(homework.id);
    Haptic.success(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    // A nudge changes the inbox and nothing else.
    context.watch<InboxStore>();
    final nudged = context.read<HomeworkStore>().nudgedAt(homework.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in missing)
              Pressable(
                onTap: () => context.open(Feature.studentProfile, arg: s.id),
                label: s.name,
                excludeChildSemantics: true,
                radius: 24,
                dip: .95,
                child: Container(
                  padding: const EdgeInsetsDirectional.fromSTEB(5, 5, 14, 5),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Avatar(s, size: 34),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          names[s.id]!,
                          style: context.type.label.copyWith(fontSize: 15),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        if (own)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Swap(
              value: nudged,
              child: nudged == null
                  ? AppButton(
                      'Remind ${Fmt.count(missing.length, 'student')}',
                      kind: ButtonKind.soft,
                      icon: Symbols.notifications_active_rounded,
                      onPressed: () => _remind(context),
                    )
                  : Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Symbols.check_circle_rounded,
                              size: 21,
                              fill: 1,
                              color: p.goodText,
                            ),
                            const SizedBox(width: 7),
                            Flexible(
                              child: Text(
                                'Reminded ${context.fmt.dayInline(nudged)} '
                                'at ${context.fmt.time(nudged)}',
                                style: context.type.label.copyWith(
                                  color: p.goodText,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ],
                        ),
                        AppButton(
                          'Remind again',
                          kind: ButtonKind.plain,
                          small: true,
                          onPressed: () => _remind(context),
                        ),
                      ],
                    ),
            ),
          ),
      ],
    );
  }
}
