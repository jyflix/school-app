import '../../core/core.dart';
import '../../data/data.dart';

import 'package:material_ui/material_ui.dart';

/// Someone who could take a lesson, and why they are a good or poor choice.
///
/// Counted besides that lesson: how many they cover [today], meaning on the day
/// it is on, and how many [covers] that week. [free] are the lessons they have
/// off that day, with this one.
typedef Candidate = ({
  Staff teacher,
  bool teaches,
  int today,
  int covers,
  int free,
});

/// The lesson a cover is for, or null when the timetable no longer has it.
Lesson? lessonOf(TimetableStore timetable, Cover cover) =>
    timetable.lesson(cover.classId, cover.date.weekday, cover.slot);

/// Everyone free to take a lesson, the best choice first.
///
/// Nobody is asked for their last free lesson of a day while others have more,
/// nor for a second one while others cover none. Only among equals does it count
/// who teaches the subject, and then who has covered least that week.
List<Candidate> candidatesFor(TimetableStore timetable, Cover cover) {
  final subject = lessonOf(timetable, cover)?.subjectId;
  final directory = timetable.directory;
  final week = schoolWeek(cover.date);
  final others = [
    for (final c in timetable.covers)
      if (c.id != cover.id &&
          !c.date.isBefore(week.first) &&
          !c.date.isAfter(week.last))
        c,
  ];
  return [
    for (final t in [
      ...timetable.freeTeachers(cover.date, cover.slot),
      // Whoever has it now counts as busy with it, but is still a choice.
      if (directory.find(cover.coverTeacherId) case final Staff s) s,
    ])
      if (others.where((c) => c.coverTeacherId == t.id) case final theirs)
        (
          teacher: t,
          teaches: t.subjectIds.contains(subject),
          today: theirs.where((c) => sameDay(c.date, cover.date)).length,
          covers: theirs.length,
          free:
              TimetableStore.slots -
              timetable
                  .teacherDay(t.id, cover.date)
                  .where((l) => l.cover?.id != cover.id)
                  .length,
        ),
  ]..sort((a, b) {
    if ((a.free > 1) != (b.free > 1)) return a.free > 1 ? -1 : 1;
    if (a.today != b.today) return a.today - b.today;
    if (a.teaches != b.teaches) return a.teaches ? -1 : 1;
    if (a.covers != b.covers) return a.covers - b.covers;
    if (a.free != b.free) return b.free - a.free;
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
