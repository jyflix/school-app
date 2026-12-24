import '../../core/core.dart';
import '../../data/data.dart';

import 'package:material_ui/material_ui.dart';

/// Someone who could take a lesson, and why they are a good or poor choice.
typedef Candidate = ({Staff teacher, bool teaches, int covers});

/// The lesson a cover is for, or null when the timetable no longer has it.
Lesson? lessonOf(TimetableStore timetable, Cover cover) =>
    timetable.lesson(cover.classId, cover.date.weekday, cover.slot);

/// How many lessons someone covers in the week of [date].
int coversThatWeek(TimetableStore timetable, String teacherId, DateTime date) {
  final week = schoolWeek(date);
  return timetable.covers
      .where(
        (c) =>
            c.coverTeacherId == teacherId &&
            !c.date.isBefore(week.first) &&
            !c.date.isAfter(week.last),
      )
      .length;
}

/// Everyone free to take a lesson. People who teach the subject come first,
/// then whoever has covered least that week.
List<Candidate> candidatesFor(TimetableStore timetable, Cover cover) {
  final subject = lessonOf(timetable, cover)?.subjectId;
  final directory = timetable.directory;
  return [
    for (final t in [
      ...timetable.freeTeachers(cover.date, cover.slot),
      // Whoever has it now counts as busy with it, but is still a choice.
      if (directory.find(cover.coverTeacherId) case final Staff s) s,
    ])
      (
        teacher: t,
        teaches: t.subjectIds.contains(subject),
        covers: coversThatWeek(timetable, t.id, cover.date),
      ),
  ]..sort((a, b) {
    if (a.teaches != b.teaches) return a.teaches ? -1 : 1;
    if (a.covers != b.covers) return a.covers - b.covers;
    return a.teacher.lastName.compareTo(b.teacher.lastName);
  });
}

/// Lessons from now on that were handed over, soonest first.
List<Cover> coversAhead(TimetableStore timetable) => [
  for (final c in timetable.covers)
    if (timetable.isAhead(c.date, c.slot))
      if (lessonOf(timetable, c) != null) c,
]..sort(bySlot);

/// Those of [coversAhead] that still need someone.
List<Cover> coversOpen(TimetableStore timetable) => [
  for (final c in coversAhead(timetable))
    if (!c.isAssigned) c,
];

int bySlot(Cover a, Cover b) {
  final day = a.date.compareTo(b.date);
  return day != 0 ? day : a.slot - b.slot;
}

/// `Today, 1:55 pm`, or `today, 1:55 pm` in the middle of a sentence.
String coverTime(BuildContext context, Cover cover, {bool inline = false}) {
  final fmt = context.fmt;
  final start = TimetableStore.periodForSlot(cover.slot).start;
  return '${inline ? fmt.dayInline(cover.date) : fmt.day(cover.date)}, '
      '${fmt.minute(start)}';
}

/// `8B Music`.
String coverName(TimetableStore timetable, Cover cover) {
  final subject = DirectoryStore.subject(lessonOf(timetable, cover)!.subjectId)
      .name;
  return '${cover.classId} $subject';
}
