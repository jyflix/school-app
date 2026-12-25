import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/school.dart';

void main() {
  late School s;
  setUp(() => s = demoSchool());

  List<AppAlert> alerts(String person) => s.inbox.forPerson(person);

  LeaveRequest ask(String person, String by, DateTime day) {
    s.leave.apply(
      personId: person,
      requestedBy: by,
      kind: LeaveKind.family,
      from: day,
      to: day,
      reason: 'Cousin wedding',
    );
    return s.leave.madeBy(by).first;
  }

  final thursday = DateTime(2026, 3, 19);

  test('withdrawing a request takes its notification back', () {
    final before = alerts(Cast.okafor).length;
    final r = ask(Cast.maya, Cast.anita, thursday);
    expect(alerts(Cast.okafor), hasLength(before + 1));
    s.leave.withdraw(r.id);
    expect(alerts(Cast.okafor), hasLength(before));
  });

  test('a decided request cannot be withdrawn', () {
    final r = ask(Cast.maya, Cast.anita, thursday);
    s.leave.decide(r.id, approve: true);
    s.leave.withdraw(r.id);
    expect(s.leave.request(r.id)?.status, LeaveStatus.approved);
  });

  test('a waiting request follows the class to its new teacher', () {
    final r = ask(Cast.maya, Cast.anita, thursday);
    s.directory.setHomeroom('8B', Cast.moreno);
    expect(s.leave.pendingFor(Cast.moreno).map((x) => x.id), contains(r.id));
    expect(s.leave.pendingFor(Cast.okafor), isEmpty);
    expect(alerts(Cast.moreno).map((a) => a.link), contains('leave:${r.id}'));
    expect(
      alerts(Cast.okafor).where((a) => a.link == 'leave:${r.id}'),
      isEmpty,
    );
  });

  test('a waiting request goes to the principal when the teacher leaves', () {
    final r = ask(Cast.maya, Cast.anita, thursday);
    s.directory.setActive(Cast.okafor, active: false);
    expect(s.leave.pendingFor(Cast.cho).map((x) => x.id), contains(r.id));
    s.directory.setHomeroom('8B', Cast.moreno);
    expect(s.leave.pendingFor(Cast.moreno).map((x) => x.id), contains(r.id));
    expect(
      s.leave.pendingFor(Cast.cho).map((x) => x.id),
      isNot(contains(r.id)),
    );
  });

  test('nobody decides about someone who has left, unless they come back', () {
    final r = ask(Cast.maya, Cast.anita, thursday);
    bool waits() => s.leave.pendingFor(Cast.okafor).any((x) => x.id == r.id);
    int news() => alerts(Cast.okafor).where((a) => a.about == r.id).length;
    s.directory.setActive(Cast.maya, active: false);
    expect(waits(), isFalse);
    expect(news(), 0);
    expect(s.leave.madeBy(Cast.anita).map((x) => x.id), isNot(contains(r.id)));
    s.directory.setActive(Cast.maya, active: true);
    expect(waits(), isTrue);
    expect(news(), 1);
  });

  test('a waiting request follows a child who changes class', () {
    final r = ask(Cast.maya, Cast.anita, thursday);
    s.directory.moveToClass(Cast.maya, '5A');
    expect(s.leave.request(r.id)!.approverId, Cast.diallo);
  });

  test('a decided request stays with whoever decided it', () {
    final r = ask(Cast.maya, Cast.anita, thursday);
    s.leave.decide(r.id, approve: false, reply: 'Exams');
    s.directory.setHomeroom('8B', Cast.moreno);
    expect(s.leave.request(r.id)!.approverId, Cast.okafor);
  });

  test('a teacher reads an answer written to them', () {
    final r = ask(Cast.okafor, Cast.okafor, thursday);
    s.leave.decide(r.id, approve: true);
    expect(
      alerts(Cast.okafor).first.body,
      'Dr Cho said yes. Your lessons are listed for cover.',
    );
  });

  test('staff without lessons are not told about cover', () {
    final r = ask(Cast.mbeki, Cast.mbeki, thursday);
    s.leave.decide(r.id, approve: true);
    expect(alerts(Cast.mbeki).first.body, 'Dr Cho said yes.');
  });

  test('the principal is not written to about their own time off', () {
    final before = alerts(Cast.cho).length;
    final r = ask(Cast.cho, Cast.cho, thursday);
    s.leave.decide(r.id, approve: true);
    expect(alerts(Cast.cho), hasLength(before));
  });
}
