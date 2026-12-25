import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/school.dart';

void main() {
  final school = demoSchool();
  final timetable = school.timetable;

  test('every class has a full week', () {
    for (final c in school.directory.classes) {
      for (var day = 1; day <= 5; day++) {
        final slots = [
          for (final l in timetable.weekly(classId: c.id, weekday: day)) l.slot,
        ];
        expect(slots, [1, 2, 3, 4, 5, 6, 7], reason: '${c.id} on day $day');
      }
    }
  });

  test('nobody is in two places at once', () {
    for (var day = 1; day <= 5; day++) {
      for (var slot = 1; slot <= TimetableStore.slots; slot++) {
        final lessons = [
          for (final c in school.directory.classes)
            timetable.lesson(c.id, day, slot)!,
        ];
        final teachers = {for (final l in lessons) l.teacherId};
        final rooms = {for (final l in lessons) l.room};
        expect(
          teachers,
          hasLength(lessons.length),
          reason: 'day $day slot $slot',
        );
        expect(rooms, hasLength(lessons.length), reason: 'day $day slot $slot');
      }
    }
  });

  test('teachers only teach their own subjects', () {
    for (final t in school.directory.teachers) {
      for (final load in timetable.teachingLoad(t.id)) {
        expect(t.subjectIds, contains(load.subjectId), reason: t.name);
      }
    }
  });

  test('someone who has left is not one of the teachers of a class', () {
    final s = demoSchool();
    Iterable<String> teachers() =>
        s.timetable.teachersOf('8B').map((t) => t.teacherId);
    expect(teachers(), contains(Cast.okafor));
    s.directory.setActive(Cast.okafor, active: false);
    expect(teachers(), isNot(contains(Cast.okafor)));
    s.directory.setActive(Cast.okafor, active: true);
    expect(teachers(), contains(Cast.okafor));
  });

  test('a stand-in gives the lesson back when its teacher returns', () {
    final s = demoSchool();
    s.directory.setActive(Cast.costa, active: false);
    final open = s.timetable.covers.firstWhere(
      (c) => c.absentTeacherId == Cast.costa,
    );
    final standIn = s.timetable.freeTeachers(open.date, open.slot).first;
    s.timetable.assignCover(open.id, standIn.id);
    s.inbox.markAllRead(standIn.id);
    s.directory.setActive(Cast.costa, active: true);
    expect(s.timetable.coverFor(open.date, open.classId, open.slot), isNull);
    expect(
      s.inbox.forPerson(standIn.id).first.title,
      'You are no longer covering ${open.classId}',
    );
  });

  test('the bell schedule has no gaps or overlaps', () {
    for (var i = 1; i < TimetableStore.bells.length; i++) {
      expect(TimetableStore.bells[i].start, TimetableStore.bells[i - 1].end);
    }
    expect(TimetableStore.bells.first.start, TimetableStore.dayStart);
    expect(TimetableStore.bells.last.end, TimetableStore.dayEnd);
  });

  test('the demo student and teacher share the lesson that is on now', () {
    final forClass = timetable.currentForClass('8B')!;
    final forTeacher = timetable.currentForTeacher(Cast.okafor)!;
    expect(forClass.lesson.key, forTeacher.lesson.key);
    expect(forClass.lesson.subjectId, 'science');
  });

  test('swapping refuses to double-book a teacher', () {
    final s = demoSchool();
    // Search for one swap that clashes and one that works, so both paths run.
    SwapClash? refused;
    var worked = false;
    final week = [
      for (var d = 1; d <= 5; d++)
        ...s.timetable.weekly(classId: '7A', weekday: d),
    ];
    for (final a in week) {
      for (final b in week) {
        if (a.key == b.key || a.subjectId == b.subjectId) continue;
        final clash = s.timetable.swapClash(a, b);
        if (clash != null && refused == null) {
          refused = s.timetable.swap(a, b);
          expect(refused, isNotNull);
          expect(
            s.timetable.lesson('7A', a.weekday, a.slot)!.subjectId,
            a.subjectId,
          );
        }
        if (clash == null && !worked) {
          expect(s.timetable.swap(a, b), isNull);
          worked = true;
          expect(
            s.timetable.lesson('7A', a.weekday, a.slot)!.subjectId,
            b.subjectId,
          );
          expect(
            s.timetable.lesson('7A', b.weekday, b.slot)!.subjectId,
            a.subjectId,
          );
          return;
        }
      }
    }
    fail('No swap was possible');
  });
}
