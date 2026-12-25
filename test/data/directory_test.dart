import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/school.dart';

void main() {
  late School s;
  setUp(() => s = demoSchool());

  Student enrol(String name, {String guardian = 'Ada Holloway'}) =>
      s.directory.enrol(
        name: name,
        classId: '8A',
        guardianName: guardian,
        guardianPhone: '+1 555 0100',
      );

  test('a class has one class teacher, whoever is asked', () {
    expect(
      s.directory.homeroomsOf(Cast.okafor).map((c) => c.id),
      contains('8B'),
    );
    s.directory.setHomeroom('8B', Cast.moreno);
    expect(s.directory.homeroomsOf(Cast.okafor), isEmpty);
    expect(
      s.directory.homeroomsOf(Cast.moreno).map((c) => c.id),
      contains('8B'),
    );
    expect(s.directory.homeroomTeacherOf(Cast.maya).id, Cast.moreno);
  });

  test('two people with one name get an address each', () {
    final first = s.directory.student(Cast.maya);
    final second = enrol(first.name);
    expect(second.email, isNot(first.email));
    final third = enrol(first.name, guardian: first.name);
    final all = [for (final p in s.directory.people) p.email.toLowerCase()];
    expect(all.toSet(), hasLength(all.length));
    expect(third.email, isNot(second.email));
  });

  test('someone who has left keeps their address', () {
    s.directory.setActive(Cast.okafor, active: false);
    final old = s.directory.staff(Cast.okafor);
    final again = s.directory.hire(
      name: old.name,
      role: Role.teacher,
      title: 'Teacher',
      phone: '+1 555 0101',
    );
    expect(again.email, isNot(old.email));
  });

  test('new students go to the smallest house', () {
    int size(House h) => s.directory.students.where((x) => x.house == h).length;
    for (var i = 0; i < 8; i++) {
      final least = [for (final h in House.values) size(h)]
          .reduce((a, b) => a < b ? a : b);
      final joined = enrol('New ${String.fromCharCode(65 + i)}');
      expect(size(joined.house), least + 1);
    }
  });

  group('changing class', () {
    List<String> news(String id) => [
      for (final a in s.inbox.forPerson(id)) a.title,
    ];

    test('tells the student, the family and the new class teacher', () {
      s.directory.moveToClass(Cast.maya, '8A');
      expect(news(Cast.maya).first, 'You are in 8A now');
      expect(news(Cast.anita).first, 'Maya is in 8A now');
      final lead = s.directory.leadOf('8A').id;
      expect(news(lead).first, 'Maya Fernandes is joining 8A');
    });

    test('can be undone, roll number and all', () {
      final before = s.directory.student(Cast.maya);
      final heard = news(Cast.anita);
      s.directory
        ..moveToClass(Cast.maya, '8A')
        ..undoMove(before);
      final after = s.directory.student(Cast.maya);
      expect(after.classId, '8B');
      expect(after.roll, before.roll);
      expect(after.inClassSince, before.inClassSince);
      expect(news(Cast.anita), heard);
    });

    test('to the class they are in already changes nothing', () {
      final before = s.directory.student(Cast.maya).toJson();
      s.directory.moveToClass(Cast.maya, '8B');
      expect(s.directory.student(Cast.maya).toJson(), before);
    });
  });

  test('a new class teacher hears of it, and so do the families', () {
    List<String> news(String id) => [
      for (final a in s.inbox.forPerson(id)) a.title,
    ];
    s.directory.setHomeroom('8B', Cast.moreno);
    expect(news(Cast.moreno).first, 'You are the class teacher of 8B now');
    expect(news(Cast.okafor).first, '8B has a new class teacher');
    expect(news(Cast.anita).first, '8B has a new class teacher');
    // A second change takes the place of the first.
    s.directory.setHomeroom('8B', Cast.okafor);
    expect(
      news(Cast.moreno),
      isNot(contains('You are the class teacher of 8B now')),
    );
    expect(
      news(Cast.anita).where((t) => t == '8B has a new class teacher'),
      hasLength(1),
    );
  });
}
