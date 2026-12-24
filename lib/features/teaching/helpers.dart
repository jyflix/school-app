import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// The next time a teacher has a class, and whether that is right now.
typedef NextLesson = ({DayLesson lesson, DateTime date, bool live});

/// A teacher's current or next lesson within a week, optionally with one class.
NextLesson? nextLesson(
  TimetableStore timetable,
  String teacherId, {
  String? classId,
}) {
  final clock = timetable.clock;
  final minute = clock.minuteOfDay;
  for (var i = 0; i <= 7; i++) {
    final date = addDays(clock.today, i);
    for (final l in timetable.teacherDay(teacherId, date)) {
      if (classId != null && l.lesson.classId != classId) continue;
      if (i == 0 && l.period.end <= minute) continue;
      return (lesson: l, date: date, live: i == 0 && l.period.contains(minute));
    }
  }
  return null;
}

/// `Now, until 10:50 am`, or `Tomorrow, 8:20 am`.
String nextLessonTime(BuildContext context, NextLesson next) {
  final fmt = context.fmt;
  final period = next.lesson.period;
  return next.live
      ? 'Now, until ${fmt.minute(period.end)}'
      : '${fmt.day(next.date)}, ${fmt.minute(period.start)}';
}

/// When something happened, inside a sentence: `just now`, `12 min ago`,
/// `at 8:20 am`, `yesterday`.
String whenInline(BuildContext context, DateTime at) {
  final fmt = context.fmt;
  if (!sameDay(at, fmt.now)) return fmt.dayInline(at);
  final gap = fmt.now.difference(at).inMinutes;
  return gap < 60 ? fmt.ago(at).toLowerCase() : 'at ${fmt.time(at)}';
}

/// A teacher's classes with the subjects they take there. The class they look
/// after comes first, even when they do not teach it.
List<({SchoolClass schoolClass, List<String> subjectIds, bool isOwn})>
teacherClasses(
  TimetableStore timetable,
  DirectoryStore directory,
  String teacherId,
) {
  final subjects = <String, List<String>>{};
  for (final l in timetable.teachingLoad(teacherId)) {
    (subjects[l.classId] ??= []).add(l.subjectId);
  }
  final own = directory.homeroomsOf(teacherId);
  return [
    for (final c in own)
      (schoolClass: c, subjectIds: subjects[c.id] ?? const [], isOwn: true),
    for (final c in directory.classes)
      if (subjects[c.id] case final taught? when !own.contains(c))
        (schoolClass: c, subjectIds: taught, isOwn: false),
  ];
}

/// First names, with as much of the last name as it takes to tell two Ayaans
/// in one class apart.
Map<String, String> firstNames(List<Student> students) {
  final sharing = <String, List<Student>>{};
  for (final s in students) {
    (sharing[s.firstName] ??= []).add(s);
  }
  String start(Student s, int letters) => s.lastName.length <= letters
      ? s.lastName
      : s.lastName.substring(0, letters);
  return {
    for (final MapEntry(key: first, value: group) in sharing.entries)
      for (final s in group)
        s.id: switch (group.length) {
          1 => first,
          _ => [
            for (var n = 1; n <= 12; n++)
              if (group.every(
                (o) => o.id == s.id || start(o, n) != start(s, n),
              ))
                '$first ${start(s, n)}',
            s.name,
          ].first,
        },
  };
}

/// A date and a minute of the day as one moment.
DateTime atMinute(DateTime date, int minute) =>
    DateTime(date.year, date.month, date.day, 0, minute);

/// The class whose register this teacher should take next today: the one in
/// front of them, else their own. Null when neither is waiting.
String? registerDue(
  TimetableStore timetable,
  AttendanceStore attendance,
  DirectoryStore directory,
  String teacherId,
) {
  final today = timetable.clock.today;
  if (!isSchoolDay(today)) return null;
  return [
    ?timetable.currentForTeacher(teacherId)?.lesson.classId,
    for (final c in directory.homeroomsOf(teacherId)) c.id,
  ].where((id) => attendance.register(id, today) == null).firstOrNull;
}

/// What a mark is called on the register: `Here`, `Late`, `Absent`, `Excused`.
String markWord(AttendanceMark mark) =>
    mark == AttendanceMark.present ? 'Here' : mark.label;

/// A solid fill for a register mark, and the ink that reads on it.
(Color, Color) markColors(AttendanceMark mark, Palette p) => switch (mark) {
  AttendanceMark.present => (p.good, Colors.white),
  AttendanceMark.late => (p.warn, p.onSun),
  AttendanceMark.absent => (p.bad, p.onAccent),
  AttendanceMark.excused => (p.inkFaint, p.canvas),
};
