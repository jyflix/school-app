import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'classroom_door.dart';
import 'helpers.dart';

/// The classes a teacher has: their own first, then whoever is next.
class ClassesPage extends StatelessWidget {
  const ClassesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().me;
    final timetable = context.watch<TimetableStore>();
    final directory = context.watch<DirectoryStore>();
    // Keeps "now" and "next" true as the day goes on.
    context.watch<SchoolClock>();

    final all = [
      for (final c in teacherClasses(timetable, directory, me.id))
        (
          schoolClass: c.schoolClass,
          subjects: Fmt.list([
            for (final id in c.subjectIds) DirectoryStore.subject(id).name,
          ]),
          isOwn: c.isOwn,
          students: directory.studentsIn(c.schoolClass.id),
          next: nextLesson(timetable, me.id, classId: c.schoolClass.id),
        ),
    ];
    final others = [
      for (final c in all)
        if (!c.isOwn) c,
    ]..sort((a, b) => _when(a.next).compareTo(_when(b.next)));
    final pupils = all.fold(0, (sum, c) => sum + c.students.length);

    return PageFrame(
      title: 'Classes',
      subtitle: all.isEmpty
          ? null
          : '${Fmt.count(all.length, 'class', 'classes')}, '
                '${Fmt.count(pupils, 'student')}',
      children: [
        if (all.isEmpty)
          const EmptyState(
            title: 'No classes yet',
            message: 'They appear here once you are on the timetable.',
            moment: 1.25,
          ),
        for (final c in all)
          if (c.isOwn)
            _OwnClass(
              schoolClass: c.schoolClass,
              subjects: c.subjects,
              students: c.students,
              next: c.next,
            ),
        if (others.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Rows(
              children: [
                for (final c in others)
                  _ClassRow(
                    schoolClass: c.schoolClass,
                    subjects: c.subjects,
                    students: c.students,
                    next: c.next,
                  ),
              ],
            ),
          ),
      ],
    );
  }

  static DateTime _when(NextLesson? next) => next == null
      ? DateTime(9999)
      : atMinute(next.date, next.lesson.period.start);
}

/// The class this teacher looks after, with today's register.
class _OwnClass extends StatelessWidget {
  const _OwnClass({
    required this.schoolClass,
    required this.subjects,
    required this.students,
    required this.next,
  });

  final SchoolClass schoolClass;
  final String subjects;
  final List<Student> students;
  final NextLesson? next;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final id = schoolClass.id;
    final today = context.select((SchoolClock c) => c.today);
    final register = context.watch<AttendanceStore>().register(id, today);
    void open() => context.open(Feature.classes, arg: id);
    final roomy =
        MediaQuery.widthOf(context) /
            MediaQuery.textScalerOf(context).scale(1) >
        280;
    return Panel(
      color: p.wash,
      onTap: open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _Door(id, lit: next?.live ?? false, width: roomy ? 86 : 54),
              SizedBox(width: roomy ? 18 : 14),
              Expanded(
                child: _Facts(
                  eyebrow: 'Your class',
                  title: schoolClass.label,
                  titleStyle: type.title,
                  subjects: subjects,
                  next: next,
                  students: students,
                ),
              ),
            ],
          ),
          if (isSchoolDay(today)) ...[
            const SizedBox(height: 16),
            register == null
                ? AppButton(
                    'Take the register',
                    icon: Feature.register.icon,
                    onPressed: () => context.open(Feature.register, arg: id),
                  )
                : Row(
                    children: [
                      Icon(Symbols.how_to_reg_rounded, color: p.goodText),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Register taken at ${context.fmt.time(register.takenAt)}',
                          style: type.small,
                        ),
                      ),
                    ],
                  ),
          ],
        ],
      ),
    );
  }
}

class _ClassRow extends StatelessWidget {
  const _ClassRow({
    required this.schoolClass,
    required this.subjects,
    required this.students,
    required this.next,
  });

  final SchoolClass schoolClass;
  final String subjects;
  final List<Student> students;
  final NextLesson? next;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: () => context.open(Feature.classes, arg: schoolClass.id),
    dip: .985,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        children: [
          _Door(schoolClass.id, lit: next?.live ?? false),
          const SizedBox(width: 18),
          Expanded(
            child: _Facts(
              title: schoolClass.label,
              titleStyle: context.type.heading,
              subjects: subjects,
              next: next,
              students: students,
            ),
          ),
          Icon(Symbols.chevron_right_rounded, color: context.colors.inkFaint),
        ],
      ),
    ),
  );
}

/// The door travels with you when the class opens.
class _Door extends StatelessWidget {
  const _Door(this.id, {required this.lit, this.width = 60});

  final String id;
  final bool lit;
  final double width;

  @override
  Widget build(BuildContext context) => HeroMode(
    enabled: !context.calm,
    child: Hero(
      tag: 'door-$id',
      child: ClassroomDoor(id, lit: lit, width: width),
    ),
  );
}

/// What to know about a class before opening it.
class _Facts extends StatelessWidget {
  const _Facts({
    this.eyebrow,
    required this.title,
    required this.titleStyle,
    required this.subjects,
    required this.next,
    required this.students,
  });

  final String? eyebrow;
  final String title;
  final TextStyle titleStyle;
  final String subjects;
  final NextLesson? next;
  final List<Student> students;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final p = context.colors;
    final next = this.next;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (eyebrow != null)
          Text(eyebrow!, style: type.caption.copyWith(color: p.inkSoft)),
        Text(title, style: titleStyle),
        const SizedBox(height: 2),
        Row(
          children: [
            if (next?.live ?? false) ...[
              const LiveDot(),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Text(
                next == null
                    ? 'No lessons this week'
                    : nextLessonTime(context, next),
                style: type.small.copyWith(
                  color: p.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        if (subjects.isNotEmpty || next != null)
          Text(
            [
              if (subjects.isNotEmpty) subjects,
              ?next?.lesson.lesson.room,
            ].join(', '),
            style: type.small,
          ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            AvatarStack(students, size: 28, max: 5),
            Text(
              Fmt.count(students.length, 'student'),
              style: type.caption.copyWith(color: p.inkSoft),
            ),
          ],
        ),
      ],
    );
  }
}
