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
