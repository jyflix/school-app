import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/due_tag.dart';
import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'class_students.dart';
import 'classroom_door.dart';
import 'helpers.dart';
import 'mini_room.dart';

/// One class: when it meets next, who is here, and how it is getting on.
class ClassPage extends StatelessWidget {
  const ClassPage(this.classId, {super.key});

  final String classId;

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<DirectoryStore>();
    final timetable = context.watch<TimetableStore>();
    final me = context.watch<SessionStore>().me;
    final schoolClass = directory.classes
        .where((c) => c.id == classId)
        .firstOrNull;
    if (schoolClass == null) {
      return const PageFrame(
        title: 'Class',
        children: [
          EmptyState(
            title: 'That class is not here',
            message: 'It may have a new name. Your classes are under Classes.',
            moment: 1.25,
          ),
        ],
      );
    }
    final students = directory.studentsIn(classId);
    final subjectIds = [
      for (final l in timetable.teachingLoad(me.id))
        if (l.classId == classId) l.subjectId,
    ];
    final isOwn = schoolClass.homeroomTeacherId == me.id;
    return PageFrame(
      title: schoolClass.label,
      subtitle: [
        if (isOwn) 'Your class',
        Fmt.count(students.length, 'student'),
      ].join(', '),
      children: [
        _NextLesson(schoolClass, subjectIds),
        _Actions(classId, subjectIds: subjectIds),
        _Today(schoolClass, students),
        _HomeworkOut(classId),
        if (isOwn || subjectIds.isNotEmpty)
          ClassAverage(classId, subjectIds: subjectIds),
        ClassStudents(students, subjectId: subjectIds.firstOrNull),
      ],
    );
  }
}

/// The classroom door, and when this teacher is next behind it.
class _NextLesson extends StatelessWidget {
  const _NextLesson(this.schoolClass, this.subjectIds);

  final SchoolClass schoolClass;
  final List<String> subjectIds;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final p = context.colors;
    final me = context.watch<SessionStore>().me;
    final minute = context.watch<SchoolClock>().minuteOfDay;
    final next = nextLesson(
      context.watch<TimetableStore>(),
      me.id,
      classId: schoolClass.id,
    );
    final live = next?.live ?? false;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          HeroMode(
            enabled: !context.calm,
            child: Hero(
              tag: 'door-${schoolClass.id}',
              child: ClassroomDoor(schoolClass.id, lit: live, width: 86),
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: next == null
                ? Text(
                    'You have no lessons with this class in the next week.',
                    style: type.small,
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (live) ...[
                            const LiveDot(),
                            const SizedBox(width: 8),
                          ],
                          Text(
                            live ? 'Now' : 'Next lesson',
                            style: type.caption.copyWith(color: p.inkSoft),
                          ),
                        ],
                      ),
                      Text(
                        live
                            ? '${next.lesson.period.end - minute} min left'
                            : nextLessonTime(context, next),
                        style: type.title,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          DirectoryStore.subject(next.lesson.lesson.subjectId)
                              .name,
                          'in ${next.lesson.lesson.room}',
                          if (live)
                            'until ${context.fmt.minute(next.lesson.period.end)}',
                        ].join(' '),
                        style: type.small,
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// The four things a teacher does with a class.
class _Actions extends StatelessWidget {
  const _Actions(this.classId, {required this.subjectIds});

  final String classId;

  /// Empty for a class they are only covering or looking after. There is no
  /// homework to set and nothing of theirs to mark there.
  final List<String> subjectIds;

  @override
  Widget build(BuildContext context) {
    final actions = [
      (
        Feature.register.icon,
        'Take the register',
        () => context.open(Feature.register, arg: classId),
      ),
      if (subjectIds.isNotEmpty) ...[
        (
          Feature.homework.icon,
          'Set homework',
          () => context.open(Feature.homework, arg: 'new-$classId'),
        ),
        (
          Feature.gradebook.icon,
          'Open the gradebook',
          () => _gradebook(context),
        ),
      ],
      (
        Feature.merits.icon,
        'Give merits',
        () => context.open(Feature.merits, arg: classId),
      ),
    ];
    // Two and two once the words need the room.
    final across = MediaQuery.textScalerOf(context).scale(1) > 1.25 ? 2 : 4;
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        spacing: 14,
        children: [
          for (var i = 0; i < actions.length; i += across)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                for (final (icon, label, onTap) in actions.skip(i).take(across))
                  Expanded(child: _Action(icon, label, onTap)),
              ],
            ),
        ],
      ),
    );
  }

  /// Opens the newest paper this class has sat, else the plain gradebook.
  void _gradebook(BuildContext context) {
    final now = context.fmt.now;
    final paper = context
        .read<ExamStore>()
        .papers(classId: classId, subjectId: subjectIds.first)
        .where((x) => !x.startsAt.isAfter(now))
        .lastOrNull;
    context.open(Feature.gradebook, arg: paper?.id);
  }
}

class _Action extends StatelessWidget {
  const _Action(this.icon, this.label, this.onTap);

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    dip: .94,
    child: Column(
      children: [
        IconMark(icon, quiet: true, size: 56),
        const SizedBox(height: 7),
        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 3,
          style: context.type.caption.copyWith(
            color: context.colors.ink,
            height: 1.2,
          ),
        ),
      ],
    ),
  );
}

/// Who is here today, as the room and in words.
class _Today extends StatelessWidget {
  const _Today(this.schoolClass, this.students);

  final SchoolClass schoolClass;
  final List<Student> students;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final today = context.select((SchoolClock c) => c.today);
    if (!isSchoolDay(today)) return const SizedBox.shrink();
    final attendance = context.watch<AttendanceStore>();
    final register = attendance.register(schoolClass.id, today);
    final names = firstNames(students);
    String who(AttendanceMark mark) => Fmt.list([
      for (final s in students)
        if (register?.marks[s.id] == mark) names[s.id]!,
    ]);
    return Section(
      title: 'Attendance today',
      child: Row(
        children: [
          MiniRoom([for (final s in students) register?.marks[s.id]]),
          const SizedBox(width: 20),
          Expanded(
            child: register == null
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('No register yet', style: type.heading),
                      const SizedBox(height: 2),
                      Text('Take it to see who is here.', style: type.small),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          text:
                              '${register.count(AttendanceMark.present) + register.count(AttendanceMark.late)}',
                          style: type.figure,
                          children: [
                            TextSpan(
                              text: ' of ${students.length} here',
                              style: type.heading,
                            ),
                          ],
                        ),
                      ),
                      for (final m in const [
                        AttendanceMark.late,
                        AttendanceMark.absent,
                        AttendanceMark.excused,
                      ])
                        if (register.count(m) > 0)
                          Text('${m.label}: ${who(m)}', style: type.small),
                      const SizedBox(height: 2),
                      Text(
                        'Taken at ${context.fmt.time(register.takenAt)}',
                        style: type.caption,
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// Homework for the class that this teacher is not finished with.
class _HomeworkOut extends StatelessWidget {
  const _HomeworkOut(this.classId);

  final String classId;

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().me;
    final store = context.watch<HomeworkStore>();
    final today = context.watch<SchoolClock>().today;
    final out = [
      for (final h in store.forClass(classId))
        if (store.teacherOf(h) == me.id)
          (
            homework: h,
            students: store.studentsFor(h).length,
            handedIn: store.submissionsFor(h.id).length,
            toMark: store
                .submissionsFor(h.id)
                .where((s) => s.state == SubmissionState.submitted)
                .length,
          ),
    ].where((e) => !e.homework.dueOn.isBefore(today) || e.toMark > 0).toList();
    if (out.isEmpty) return const SizedBox.shrink();
    return Section(
      title: 'Homework out',
      child: Rows(
        indent: 58,
        children: [
          for (final e in out)
            RowTile(
              leading: SubjectMark(e.homework.subjectId),
              title: e.homework.title,
              subtitleWidget: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    [
                      '${e.handedIn} of ${e.students} handed in',
                      if (e.toMark > 0) '${e.toMark}\u00A0to\u00A0mark',
                    ].join(', '),
                    style: context.type.small,
                  ),
                  const SizedBox(height: 7),
                  ProgressLine(
                    e.students == 0 ? 0 : e.handedIn / e.students,
                    height: 5,
                  ),
                ],
              ),
              // Once all of it is in, nobody is late with it.
              trailing: e.handedIn < e.students
                  ? DueTag(e.homework.dueOn)
                  : null,
              onTap: () => context.open(Feature.homework, arg: e.homework.id),
            ),
        ],
      ),
    );
  }
}
