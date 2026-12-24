import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';

void main() {
  late School s;
  late FamilyStore family;
  setUp(() {
    s = demoSchool();
    family = s.family;
  });

  MeetingSlot free() => family
      .slots(teacherId: Cast.solberg)
      .firstWhere((slot) => !slot.isBooked);
  bool book(MeetingSlot slot) =>
      family.book(slot.id, guardianId: Cast.anita, studentId: Cast.maya);
  List<String> news(String person) => [
    for (final a in s.inbox.forPerson(person)) '${a.title}. ${a.body}',
  ];

  test('a meeting a family calls off is news once, and its time is free', () {
    final before = news(Cast.solberg).length;
    final slot = free();
    book(slot);
    family.cancelBooking(slot.id, by: Cast.anita);
    expect(news(Cast.solberg), hasLength(before + 1));
    expect(news(Cast.solberg).first, contains('Maya Fernandes'));
    expect(book(slot), isTrue);
  });

  test('a time a teacher calls off is not offered to other families', () {
    final slot = free();
    book(slot);
    family.cancelBooking(slot.id, by: Cast.solberg);
    expect(
      family.slots(teacherId: Cast.solberg).map((x) => x.id),
      isNot(contains(slot.id)),
    );
    expect(book(slot), isFalse);
    expect(news(Cast.anita).first, contains('book another time'));
  });

  test('a meeting that has begun cannot be booked', () {
    final begun = s.clock.now.subtract(const Duration(minutes: 2));
    family.openSlots(
      Cast.solberg,
      begun,
      begun.add(const Duration(minutes: 10)),
    );
    final slot = family.slots(teacherId: Cast.solberg).first;
    expect(slot.startsAt, begun);
    expect(book(slot), isFalse);
  });

  test('a changed answer takes the place of the first', () {
    final by = family.form('form-trip')!.createdBy;
    for (final agreed in [true, false]) {
      family.sign(
        'form-trip',
        studentId: Cast.maya,
        signedBy: Cast.anita,
        agreed: agreed,
        signature: const [],
      );
    }
    final heard = news(by).where((n) => n.startsWith('Maya Fernandes: '));
    expect(heard.single, startsWith('Maya Fernandes: no'));
  });

  test('a second reminder takes the place of the first', () {
    int reminders() =>
        news(Cast.anita).where((n) => n.startsWith('Still to sign')).length;
    final before = reminders();
    family
      ..remind('form-trip')
      ..remind('form-trip');
    expect(reminders(), before + 1);
  });

  test('a reminder for one class does not stand beside one for all', () {
    final formClass = family.form('form-trip')!.classIds.first;
    int reminders(String id) =>
        news(id).where((n) => n.startsWith('Still to sign')).length;
    final waiting = family.unanswered('form-trip', classIds: [formClass]);
    final parent = waiting.first.guardianIds.first;
    final before = reminders(parent);
    family
      ..remind('form-trip', classIds: [formClass])
      ..remind('form-trip');
    expect(reminders(parent), before + 1);
  });

  test('an answer takes the reminder away, once every child has one', () {
    int reminders() =>
        news(Cast.anita).where((n) => n.startsWith('Still to sign')).length;
    final before = reminders();
    final form = family.createForm(
      title: 'Photos on the website',
      details: 'May we show pictures of your child?',
      classIds: ['5A', '8B'],
      dueOn: addDays(s.clock.today, 5),
      createdBy: Cast.okafor,
    );
    family.remind(form.id);
    expect(reminders(), before + 1);
    void sign(String child) => family.sign(
      form.id,
      studentId: child,
      signedBy: Cast.anita,
      agreed: true,
      signature: const [],
    );
    sign(Cast.maya);
    expect(reminders(), before + 1);
    sign(Cast.leo);
    expect(reminders(), before);
  });

  test('a task put back twice is there once', () {
    final task = s.learning.addTask(Cast.maya, 'Pack my bag', s.clock.today);
    s.learning
      ..removeTask(task.id)
      ..restoreTask(task)
      ..restoreTask(task);
    expect(
      s.learning.tasksFor(Cast.maya).where((t) => t.id == task.id).length,
      1,
    );
  });
}
