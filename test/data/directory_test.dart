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

  test('staff are found by the name everyone calls them', () {
    List<String> found(String words) => [
      for (final p in s.directory.search(words)) p.id,
    ];
    for (final words in ['Mr Okafor', 'mr. okafor', 'Mr  O', 'Samuel Okafor']) {
      expect(found(words).first, Cast.okafor, reason: words);
    }
    expect(found('okaf'), [Cast.okafor]);
    expect(found('Ms Brown').map(s.directory.nameOf), ['Ms Brown']);
    // Someone whose own name starts that way still comes first.
    expect(found('Maya').first, Cast.maya);
    expect(found(' . '), isEmpty);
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

    test('undone after an earlier one leaves the news of that one', () {
      s.directory.moveToClass(Cast.maya, '8A');
      final before = s.directory.student(Cast.maya);
      final heard = news(Cast.maya), unread = s.inbox.unread(Cast.maya);
      final earlier = s.directory.moveToClass(Cast.maya, '7B');
      expect(news(Cast.maya), isNot(contains('You are in 8A now')));
      s.directory.undoMove(before, earlier);
      expect(s.directory.student(Cast.maya).classId, '8A');
      expect(news(Cast.maya), heard);
      expect(s.inbox.unread(Cast.maya), unread);
    });

    test('gives nobody the number of someone who has left the class', () {
      final last = s.directory.studentsIn('8A').last;
      s.directory
        ..setActive(last.id, active: false)
        ..moveToClass(Cast.maya, '8A');
      enrol('Ruth Holloway');
      s.directory.setActive(last.id, active: true);
      final numbers = [for (final x in s.directory.studentsIn('8A')) x.roll];
      expect(numbers.toSet(), hasLength(numbers.length));
      expect(s.directory.student(last.id).roll, last.roll);
    });

    test('to the class they are in already changes nothing', () {
      final before = s.directory.student(Cast.maya).toJson();
      s.directory.moveToClass(Cast.maya, '8B');
      expect(s.directory.student(Cast.maya).toJson(), before);
    });
  });

  group('leaving', () {
    test(
      'parents with no other child here go and come back with a student',
      () {
        bool here(String id) => s.directory.person(id).active;
        final only = s.directory.students.firstWhere(
          (x) => s.directory.childrenOf(x.guardianIds.single).length == 1,
        );
        s.directory
          ..setActive(only.id, active: false)
          ..setActive(Cast.maya, active: false);
        expect(here(only.guardianIds.single), isFalse);
        // Leo is still here.
        expect(here(Cast.anita), isTrue);
        s.directory.setActive(only.id, active: true);
        expect(here(only.guardianIds.single), isTrue);
      },
    );

    test('a parent who was gone before their child does not come back', () {
      final (s, pass) = tickingSchool();
      final maya = s.directory.student(Cast.maya);
      const other = Guardian(
        id: 'par-other',
        name: 'Rohan Fernandes',
        email: 'rohan@example.org',
        phone: '+1 555 0102',
        childIds: [Cast.maya],
      );
      s.directory
        ..updatePerson(other)
        ..updatePerson(
          maya.copyWith(guardianIds: [...maya.guardianIds, other.id]),
        )
        ..setActive(other.id, active: false);
      pass(const Duration(days: 1));
      s.directory
        ..setActive(Cast.maya, active: false)
        ..setActive(Cast.maya, active: true);
      expect(s.directory.guardiansOf(Cast.maya).map((g) => g.id), [Cast.anita]);
    });

    test('a parent does not come back without one of their children', () {
      bool here(String id) => s.directory.person(id).active;
      s.directory
        ..setActive(Cast.maya, active: false)
        ..setActive(Cast.leo, active: false)
        ..setActive(Cast.anita, active: true);
      expect(here(Cast.anita), isFalse);
      s.directory.setActive(Cast.leo, active: true);
      expect(here(Cast.anita), isTrue);
      expect(here(Cast.maya), isFalse);
    });

    test('the day someone left stays when they are marked once more', () {
      final (s, pass) = tickingSchool();
      s.directory.setActive(Cast.okafor, active: false);
      final day = s.clock.today;
      pass(const Duration(days: 1));
      s.directory.setActive(Cast.okafor, active: false);
      expect(s.directory.person(Cast.okafor).leftOn, day);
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
    s.directory.setHomeroom('8B', Cast.zhang);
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
