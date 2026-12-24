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
}
