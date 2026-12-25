import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/school.dart';

void main() {
  late School s;

  /// Three lessons of Mr Okafor on different days, all given to Ms Diallo.
  late List<Cover> three;

  /// What someone is told about cover, newest first.
  List<AppAlert> news(String id) => [
    for (final a in s.inbox.forPerson(id))
      if (a.title.contains('cover')) a,
  ];
  List<String> titles(String id) => [for (final a in news(id)) a.title];

  setUp(() {
    s = demoSchool();
    s.leave.apply(
      personId: Cast.okafor,
      requestedBy: Cast.okafor,
      kind: LeaveKind.sick,
      from: s.clock.today,
      to: addDays(s.clock.today, 3),
      reason: 'Flu.',
    );
    s.leave.decide(s.leave.madeBy(Cast.okafor).first.id, approve: true);
    three = [
      for (final day in [18, 19, 20])
        s.timetable.covers.firstWhere(
          (c) =>
              c.absentTeacherId == Cast.okafor &&
              c.date.day == day &&
              s.timetable
                  .freeTeachers(c.date, c.slot)
                  .any((t) => t.id == Cast.diallo),
        ),
    ];
    s.timetable.assignCovers([for (final c in three) c.id], (_) => Cast.diallo);
  });

  test('several lessons given at once are one message', () {
    final told = news(Cast.diallo).single;
    expect(told.title, 'You are covering 3 lessons');
    expect(
      told.body,
      'Wednesday 18 March to Friday 20 March, for Mr Okafor. Thank you.',
    );
    expect(told.link, 'cover');
  });

  test('one that moves on before they are read about is never mentioned', () {
    s.timetable.assignCover(three.last.id, Cast.haddad);
    expect(titles(Cast.diallo), ['You are covering 2 lessons']);
    s.timetable.assignCover(three.first.id, Cast.haddad);
    expect(titles(Cast.diallo), ['You are covering ${three[1].classId}']);
    s.timetable.assignCover(three[1].id, null);
    expect(titles(Cast.diallo), isEmpty);
  });

  test('one that moves on later is a message of its own', () {
    s.inbox.markAllRead(Cast.diallo);
    s.timetable.assignCover(three.last.id, Cast.haddad);
    expect(titles(Cast.diallo), [
      'You are no longer covering ${three.last.classId}',
      'You are covering 3 lessons',
    ]);
    expect(news(Cast.diallo).first.body, contains('is with Ms Haddad now'));
  });

  test('all of them taken back at once are one message, or none', () {
    void takeBack() =>
        s.timetable.assignCovers([for (final c in three) c.id], (_) => null);
    takeBack();
    expect(titles(Cast.diallo), isEmpty);

    s.timetable.assignCovers([for (final c in three) c.id], (_) => Cast.diallo);
    s.inbox.markAllRead(Cast.diallo);
    takeBack();
    expect(titles(Cast.diallo), ['3 lessons are no longer yours to cover']);
  });

  group('lessons that come back to their stand-in', () {
    Iterable<String?> standIns() => [
      for (final t in three)
        s.timetable.coverFor(t.date, t.classId, t.slot)?.coverTeacherId,
    ];
    final all = List.filled(3, Cast.diallo);

    /// Ms Diallo asks for some of the days off, and gets them.
    String off(int from, int to) {
      s.leave.apply(
        personId: Cast.diallo,
        requestedBy: Cast.diallo,
        kind: LeaveKind.sick,
        from: DateTime(2026, 3, from),
        to: DateTime(2026, 3, to),
        reason: 'Flu.',
      );
      final id = s.leave.madeBy(Cast.diallo).first.id;
      s.leave.decide(id, approve: true);
      return id;
    }

    test('at once are told in one message, which is the only one', () {
      for (final read in [false, true]) {
        s.inbox.markAllRead(Cast.diallo);
        final id = off(18, 20);
        expect(standIns(), everyElement(isNull));
        expect(titles(Cast.diallo), ['3 lessons are no longer yours to cover']);
        if (read) s.inbox.markAllRead(Cast.diallo);
        s.leave.reopen(id);
        expect(standIns(), all);
        expect(titles(Cast.diallo), ['You are covering 3 lessons']);
        // Only news to someone who had read that they were gone.
        expect(news(Cast.diallo).single.read, !read);
        s.leave.withdraw(id);
      }
    });

    test('come back when the stand-in does, who left by mistake', () {
      s.inbox.markAllRead(Cast.diallo);
      s.directory.setActive(Cast.diallo, active: false);
      expect(standIns(), everyElement(isNull));
      s.directory.setActive(Cast.diallo, active: true);
      expect(standIns(), all);
      expect(titles(Cast.diallo), ['You are covering 3 lessons']);
    });

    test('come back only for the days they are in after all', () {
      s.inbox.markAllRead(Cast.diallo);
      off(17, 20);
      s.leave.comeBack(
        s.leave.madeBy(Cast.diallo).first.id,
        DateTime(2026, 3, 19),
        by: Cast.diallo,
      );
      expect(standIns(), [null, Cast.diallo, Cast.diallo]);
      expect(titles(Cast.diallo).first, 'You are covering 2 lessons');
    });

    test('with one they had not heard of are not said to be gone', () {
      s.inbox.markAllRead(Cast.diallo);
      final fourth = s.timetable.covers.firstWhere(
        (c) =>
            !c.isAssigned &&
            c.date.day > 17 &&
            c.absentTeacherId == Cast.okafor &&
            s.timetable
                .freeTeachers(c.date, c.slot)
                .any((t) => t.id == Cast.diallo),
      );
      s.timetable.assignCover(fourth.id, Cast.diallo);
      final id = off(18, 20);
      expect(titles(Cast.diallo), ['3 lessons are no longer yours to cover']);
      s.leave.reopen(id);
      expect(titles(Cast.diallo), ['You are covering 4 lessons']);
      expect(news(Cast.diallo).single.read, isFalse);
    });

    test('one by one are not said to be gone once all are back', () {
      const gone = '3 lessons are no longer yours to cover';
      s.inbox.markAllRead(Cast.diallo);
      s.timetable.assignCovers([for (final c in three) c.id], (_) => null);
      for (final c in three) {
        expect(titles(Cast.diallo), contains(gone));
        s.timetable.assignCover(c.id, Cast.diallo);
      }
      expect(standIns(), all);
      expect(titles(Cast.diallo), hasLength(3));
      expect(titles(Cast.diallo), isNot(contains(gone)));
    });

    test('are news as long as nobody had read that they were theirs', () {
      final id = off(18, 20);
      expect(titles(Cast.diallo), isEmpty);
      s.leave.reopen(id);
      expect(titles(Cast.diallo), ['You are covering 3 lessons']);
      expect(news(Cast.diallo).single.read, isFalse);
    });
  });

  test('a stand-in who gets the lesson for good is told only that', () {
    s.inbox.markAllRead(Cast.diallo);
    final before = s.inbox.forPerson(Cast.diallo);
    final c = three.first;
    final lesson = s.timetable.lesson(c.classId, c.date.weekday, c.slot)!;
    s.timetable.setLesson(lesson.copyWith(teacherId: Cast.diallo));
    final told = s.inbox.forPerson(Cast.diallo);
    expect(told, hasLength(before.length + 1));
    expect(told.first.title, 'You have a new lesson with ${c.classId}');

    // The others too, one after the other.
    for (final c in three.skip(1)) {
      final lesson = s.timetable.lesson(c.classId, c.date.weekday, c.slot)!;
      if (lesson.teacherId != Cast.okafor) continue;
      s.timetable.setLesson(lesson.copyWith(teacherId: Cast.diallo));
    }
    expect(titles(Cast.diallo), isEmpty);
  });

  test('a stand-in keeps to one message after the app was closed', () {
    final saved = jsonDecode(jsonEncode(s.timetable.toJson()));
    s.timetable.restore(saved as Json);
    s.timetable.assignCover(three.last.id, Cast.haddad);
    expect(titles(Cast.diallo), ['You are covering 2 lessons']);
  });

  test('leave that ends early gives every lesson back in one message', () {
    s.inbox.markAllRead(Cast.diallo);
    s.leave.comeBack(
      s.leave.madeBy(Cast.okafor).first.id,
      addDays(s.clock.today, 1),
      by: Cast.okafor,
    );
    expect(titles(Cast.diallo), ['3 lessons are no longer yours to cover']);
  });
}
