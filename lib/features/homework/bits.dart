import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';

/// Shown when a link leads to homework that is not there, or not yours.
class GonePage extends StatelessWidget {
  const GonePage(this.feature, {super.key, required this.title, this.message});

  final Feature feature;
  final String title;
  final String? message;

  @override
  Widget build(BuildContext context) => PageFrame(
    title: feature.title,
    children: [
      EmptyState(
        title: title,
        message: message,
        moment: 1.25,
        action: 'Back',
        onAction: () => Navigator.maybePop(context),
      ),
    ],
  );
}

/// For a teacher, in place of homework that has been taken back.
const goneHomework = GonePage(
  Feature.homework,
  title: 'That homework is gone',
  message: 'Everything you have set is under Homework.',
);

/// Opens one student's copy of a homework. Two children can have the same one,
/// so for a parent the link says whose.
void openCopy(BuildContext context, Homework homework, Student student) =>
    context.open(
      Feature.homework,
      arg: context.read<SessionStore>().role == Role.parent
          ? '${homework.id}/${student.id}'
          : homework.id,
    );

/// For pages that say "today" or "was due". Builds them again every minute, so
/// that none of them goes on saying it when it is no longer true.
void watchMinute(BuildContext context) =>
    context.select((SchoolClock c) => (c.today, c.minuteOfDay));

/// First names, with as much of the last name as it takes to tell two people
/// in one class apart.
Map<String, String> shortNames(List<Student> students) {
  final sharing = <String, List<Student>>{};
  for (final s in students) {
    (sharing[s.firstName] ??= []).add(s);
  }
  String start(Student s, int letters) => s.lastName.length <= letters
      ? s.lastName
      : s.lastName.substring(0, letters);
  String among(Student s, List<Student> group) {
    if (group.length == 1) return s.firstName;
    for (var n = 1; n <= 12; n++) {
      final short = start(s, n);
      if (group.every((o) => o.id == s.id || start(o, n) != short)) {
        return '${s.firstName} $short';
      }
    }
    return s.name;
  }

  return {
    for (final group in sharing.values)
      for (final s in group) s.id: among(s, group),
  };
}

/// Keeps a time or an amount in one piece, so that `pm` is never left alone at
/// the start of a line.
String unbroken(String text) => text.replaceAll(' ', '\u00A0');

/// `Today, 10:24 am`, for work that is in.
String handedInAt(BuildContext context, Submission work) {
  final at = work.submittedAt!;
  return '${context.fmt.day(at)}, ${unbroken(context.fmt.time(at))}';
}

/// When a class should have work ready: the start of their next lesson in the
/// subject, looking up to three weeks ahead. Null when there is none.
DateTime? nextLesson(
  TimetableStore timetable, {
  required String classId,
  required String subjectId,
  required DateTime after,
}) {
  for (var i = 1; i <= 21; i++) {
    final day = addDays(dayOf(after), i);
    final start = lessonOn(
      timetable,
      classId: classId,
      subjectId: subjectId,
      day: day,
    );
    if (start != null) return start;
  }
  return null;
}

/// When a class has a subject on one day, or null when it does not.
DateTime? lessonOn(
  TimetableStore timetable, {
  required String classId,
  required String subjectId,
  required DateTime day,
}) {
  if (!isSchoolDay(day)) return null;
  for (final l in timetable.classDay(classId, day)) {
    if (l.lesson.subjectId == subjectId) {
      return DateTime(day.year, day.month, day.day, 0, l.period.start);
    }
  }
  return null;
}

/// A class as the plate on its door.
class ClassPlate extends StatelessWidget {
  const ClassPlate(this.classId, {super.key, this.size = 44});

  final String classId;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Semantics(
      label: 'Grade $classId',
      excludeSemantics: true,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: p.hill,
          borderRadius: BorderRadius.circular(size * .28),
        ),
        child: Text(
          classId,
          textScaler: TextScaler.noScaling,
          style: context.type.number.copyWith(
            color: Colors.white,
            fontSize: size * .4,
          ),
        ),
      ),
    );
  }
}

/// What is wrong and how to fix it, beside whatever it is about.
class ProblemLine extends StatelessWidget {
  const ProblemLine(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Semantics(
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Symbols.error_rounded, size: 20, fill: 1, color: p.badText),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: context.type.small.copyWith(color: p.badText),
            ),
          ),
        ],
      ),
    );
  }
}

/// The subject, when it is due, and what it is worth.
class TaskFacts extends StatelessWidget {
  const TaskFacts(this.homework, {super.key, this.settled = false});

  final Homework homework;

  /// Handed in or marked, so the due date no longer presses.
  final bool settled;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final fmt = context.fmt;
    final due = homework.dueOn;
    final late = !settled && due.isBefore(fmt.now);
    return MergeSemantics(
      child: Row(
        children: [
          SubjectMark(homework.subjectId, size: 48),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${due.isBefore(fmt.now) ? 'Was due' : 'Due'} '
                  '${fmt.dayInline(due)}, ${unbroken(fmt.time(due))}',
                  style: type.heading.copyWith(color: late ? p.badText : null),
                ),
                const SizedBox(height: 2),
                Text(
                  '${unbroken(Fmt.count(homework.points, 'point'))}, '
                  'about ${unbroken(Fmt.minutes(homework.minutes))}',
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

/// What there is to do, before the page to do it on.
class TaskAhead extends StatelessWidget {
  const TaskAhead(this.homework, {super.key});

  final Homework homework;

  @override
  Widget build(BuildContext context) {
    final late = homework.dueOn.isBefore(context.fmt.now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TaskFacts(homework),
        if (late && context.read<SessionStore>().role == Role.student)
          const Padding(
            padding: EdgeInsets.only(top: 14),
            child: Note(
              'This is overdue. You can still hand it in.',
              icon: Symbols.error_rounded,
              tone: Tone.bad,
            ),
          ),
        const SizedBox(height: 16),
        Text(homework.brief, style: context.type.body),
      ],
    );
  }
}

/// What was asked, at the end of a page that is about something else.
class TheTask extends StatelessWidget {
  const TheTask(this.homework, {super.key});

  final Homework homework;

  @override
  Widget build(BuildContext context) => Section(
    title: 'The task',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TaskFacts(homework, settled: true),
        const SizedBox(height: 14),
        Text(homework.brief, style: context.type.body),
      ],
    ),
  );
}
