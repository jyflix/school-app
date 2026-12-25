import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/child_switch.dart';
import '../../app/nav.dart';
import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'child_merits.dart';
import 'child_portrait.dart';
import 'family_bits.dart';
import 'leave_form.dart';

/// Everything about one child: who they are at school, how they are doing, and
/// the people who teach them.
class ChildPage extends StatelessWidget {
  const ChildPage({super.key, this.id});

  /// The child a link is about.
  final String? id;

  @override
  Widget build(BuildContext context) =>
      StudentScope(id: id, title: Feature.child.title, builder: _page);

  Widget _page(BuildContext context, Student child) {
    final directory = context.watch<DirectoryStore>();
    final teacher = directory.homeroomTeacherOf(child.id);
    final own = classTeacher(directory, directory.classById(child.classId));
    return PageFrame(
      title: child.name,
      children: slideToChild(child, [
        const ChildSwitch(),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ChildPortrait(child),
            const SizedBox(height: 6),
            _TeacherRow(
              teacher,
              leading: Avatar(teacher),
              title: teacher.displayName,
              subtitle: own == null
                  ? 'Looks after ${child.classId} for now'
                  : 'Class teacher of ${child.classId}',
            ),
          ],
        ),
        _Figures(child),
        _Shortcuts(child),
        Section(
          title: 'Recent merits',
          action: 'All',
          onAction: () => context.open(Feature.achievements, arg: child.id),
          child: RecentMerits(child),
        ),
        Section(title: 'Teachers', child: _Teachers(child)),
      ]),
    );
  }
}

/// Someone who teaches this child. The whole row opens the chat, and the button
/// says that it does.
class _TeacherRow extends StatelessWidget {
  const _TeacherRow(
    this.teacher, {
    required this.leading,
    required this.title,
    required this.subtitle,
  });

  final Staff teacher;
  final Widget leading;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    void chat() => chatWith(context, teacher.id);
    return RowTile(
      leading: leading,
      title: title,
      subtitle: subtitle,
      trailing: RoundButton(
        icon: Symbols.chat_bubble_rounded,
        label: 'Message ${teacher.displayName}',
        color: p.accent,
        background: p.wash,
        iconSize: 21,
        onTap: chat,
      ),
      onTap: chat,
    );
  }
}

/// Four numbers, each a door to the page behind it.
class _Figures extends StatelessWidget {
  const _Figures(this.child);

  final Student child;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final fmt = context.fmt;
    // Homework becomes late on its own.
    context.select((SchoolClock c) => c.minuteOfDay);
    final summary = context.watch<AttendanceStore>().summary(child.id);
    final exams = context.watch<ExamStore>();
    final homework = context.watch<HomeworkStore>();
    final recognition = context.watch<RecognitionStore>();

    final latest = exams.published
        .where((e) => exams.overall(child.id, e.id) != null)
        .lastOrNull;
    final overall = latest == null ? null : exams.overall(child.id, latest.id);
    final open = homework.openFor(child.id);
    final late = open
        .where((h) => homework.statusFor(h, child.id) == HomeworkStatus.overdue)
        .length;
    final merits = recognition.meritsFor(child.id);
    final missed = summary.absent + summary.excused;

    final attendance = Stat(
      label: 'Attendance',
      value: summary.days == 0 ? 'New' : Fmt.percent(summary.rate),
      detail: summary.days == 0
          ? 'No registers yet'
          : missed == 0
          ? 'Every day this term'
          : '${Fmt.count(missed, 'day')} missed',
      tone: summary.rate >= .9 ? Tone.plain : Tone.warn,
      onTap: () => context.open(Feature.attendance, arg: child.id),
    );
    final result = Stat(
      label: latest?.name ?? 'Results',
      value: overall == null ? 'None yet' : Fmt.percent(overall / 100),
      detail: latest == null
          ? 'After the first exams'
          : 'Class average '
                '${Fmt.percent(exams.averageBeside(child.id, latest.id)! / 100)}',
      onTap: () => context.open(
        Feature.reportCard,
        arg: latest == null ? null : '${latest.id}/${child.id}',
      ),
    );
    final work = Stat(
      label: 'Homework to do',
      value: '${open.length}',
      detail: late > 0
          ? '$late overdue'
          : open.isEmpty
          ? 'All handed in'
          : 'Next due ${fmt.dayInline(open.first.dueOn)}',
      tone: late > 0 ? Tone.bad : Tone.plain,
      onTap: () => context.open(Feature.homework),
    );
    final points = Stat(
      label: 'Merit points',
      value: '${recognition.pointsOf(child.id)}',
      detail: merits.isEmpty
          ? 'None yet'
          : 'Last one ${fmt.dayInline(merits.first.at)}',
      onTap: () => context.open(Feature.achievements, arg: child.id),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: p.line),
            bottom: BorderSide(color: p.line),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            StatRow(children: [attendance, result]),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Divider(height: 1, thickness: 1, color: p.line),
            ),
            StatRow(children: [work, points]),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }
}

/// The things a parent most often comes here to do.
class _Shortcuts extends StatelessWidget {
  const _Shortcuts(this.child);

  final Student child;

  @override
  Widget build(BuildContext context) {
    final today = context.select((SchoolClock c) => c.today);
    final items = <(IconData, String, VoidCallback)>[
      (
        Feature.gatePass.icon,
        'Leave early',
        () => context.open(Feature.gatePass),
      ),
      (
        Symbols.sick_rounded,
        'Report an absence',
        () => context.push(
          LeaveForm(
            kind: LeaveKind.sick,
            day: isSchoolDay(today) ? today : null,
            title: 'Report an absence',
          ),
          name: Feature.leave.name,
        ),
      ),
      (Feature.meetings.icon, 'Meetings', () => context.open(Feature.meetings)),
      (
        Feature.health.icon,
        'Health',
        () => context.open(Feature.health, arg: child.id),
      ),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: LayoutBuilder(
        builder: (context, box) {
          final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
          final across = box.maxWidth / 4 < 76 * scale ? 2 : 4;
          return Wrap(
            runSpacing: 14,
            children: [
              for (final (icon, label, go) in items)
                SizedBox(
                  width: box.maxWidth / across,
                  child: Pressable(
                    onTap: go,
                    dip: .9,
                    child: Column(
                      children: [
                        IconMark(icon, quiet: true, size: 56),
                        const SizedBox(height: 7),
                        Text(
                          label,
                          textAlign: TextAlign.center,
                          style: context.type.caption.copyWith(
                            color: context.colors.ink,
                            fontSize: 13.5,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Teachers extends StatelessWidget {
  const _Teachers(this.child);

  final Student child;

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<DirectoryStore>();
    final list = context.watch<TimetableStore>().teachersOf(child.classId);
    return Rows(
      indent: 58,
      children: [
        for (final t in list)
          if (directory.find(t.teacherId) case final Staff teacher)
            _TeacherRow(
              teacher,
              leading: SubjectMark(t.subjectId),
              title: DirectoryStore.subject(t.subjectId).name,
              subtitle: teacher.displayName,
            ),
      ],
    );
  }
}
