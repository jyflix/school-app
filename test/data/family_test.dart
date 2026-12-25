import 'dart:convert';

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

  group('meetings need their teacher', () {
    /// Books a time of Mr Okafor's for Maya's parent.
    MeetingSlot booked() {
      final slot = family
          .slots(teacherId: Cast.okafor)
          .firstWhere((slot) => !slot.isBooked);
      expect(book(slot), isTrue);
      return slot;
    }

    void takeOff(String teacher, DateTime day) {
      s.leave.apply(
        personId: teacher,
        requestedBy: teacher,
        kind: LeaveKind.medical,
        from: day,
        to: day,
        reason: 'An operation on my knee',
      );
      s.leave.decide(s.leave.madeBy(teacher).first.id, approve: true);
    }

    List<String> about(String person, String title) => [
      for (final n in news(person))
        if (n.startsWith(title)) n,
    ];

    test('someone who has left offers no times until they are back', () {
      final before = family.slots(teacherId: Cast.okafor).length;
      final slot = family
          .slots(teacherId: Cast.okafor)
          .firstWhere((slot) => !slot.isBooked);
      s.directory.setActive(Cast.okafor, active: false);
      expect(family.slots(teacherId: Cast.okafor), isEmpty);
      expect(book(slot), isFalse);
      s.directory.setActive(Cast.okafor, active: true);
      expect(family.slots(teacherId: Cast.okafor), hasLength(before));
      expect(book(slot), isTrue);
    });

    test('a day off has no times', () {
      final slot = family
          .slots(teacherId: Cast.okafor)
          .firstWhere((slot) => !slot.isBooked);
      final later = addDays(dayOf(slot.startsAt), 2);
      family.openSlots(
        Cast.okafor,
        later.add(const Duration(hours: 16)),
        later.add(const Duration(hours: 16, minutes: 30)),
      );
      takeOff(Cast.okafor, slot.startsAt);
      expect(
        {
          for (final x in family.slots(teacherId: Cast.okafor))
            dayOf(x.startsAt),
        },
        {later},
      );
      expect(book(slot), isFalse);
    });

    test('a booked meeting is off once the teacher has left', () {
      final slot = booked();
      s.directory.setActive(Cast.okafor, active: false);
      expect(
        family.slots(guardianId: Cast.anita).map((x) => x.id),
        isNot(contains(slot.id)),
      );
      final heard = about(Cast.anita, 'Your meeting with Mr Okafor is off');
      expect(heard.single, contains('has left the school'));
      expect(heard.single, contains('Maya'));
      // Something else changes, and nobody hears it twice.
      s.directory.setActive(Cast.costa, active: false);
      expect(
        about(Cast.anita, 'Your meeting with Mr Okafor is off'),
        hasLength(1),
      );
    });

    test('a booked meeting on a day off is off, without saying why', () {
      final slot = booked();
      takeOff(Cast.okafor, slot.startsAt);
      expect(
        family.slots(guardianId: Cast.anita).map((x) => x.id),
        isNot(contains(slot.id)),
      );
      final heard = about(Cast.anita, 'Your meeting with Mr Okafor is off');
      expect(heard.single, contains('away that day'));
      expect(heard.single, isNot(contains('knee')));
      expect(heard.single.toLowerCase(), isNot(contains('medical')));
      // The teacher knows that the families know.
      final day = 'on Tuesday 24 March are off';
      expect(news(Cast.okafor).where((n) => n.contains(day)), hasLength(1));
    });

    test('a meeting is on again when the teacher is back', () {
      final slot = booked();
      final before = news(Cast.anita);
      s.directory.setActive(Cast.okafor, active: false);
      s.directory.setActive(Cast.okafor, active: true);
      expect(
        family.slots(guardianId: Cast.anita).map((x) => x.id),
        contains(slot.id),
      );
      // It was a slip, and she had not read about it.
      expect(news(Cast.anita), before);

      s.directory.setActive(Cast.okafor, active: false);
      s.inbox.markAllRead(Cast.anita);
      s.directory.setActive(Cast.okafor, active: true);
      expect(news(Cast.anita).first, contains('is on after all'));
      expect(about(Cast.anita, 'Your meeting with Mr Okafor is off'), isEmpty);
    });

    test('a meeting that has been replaced stays off', () {
      final first = booked();
      s.directory.setActive(Cast.okafor, active: false);
      s.inbox.markAllRead(Cast.anita);
      final second = family
          .slots()
          .where((x) => !x.isBooked && x.overlaps(first))
          .first;
      expect(book(second), isTrue);
      final before = news(Cast.anita);
      s.directory.setActive(Cast.okafor, active: true);
      final theirs = family.slots(guardianId: Cast.anita).map((x) => x.id);
      expect(theirs, contains(second.id));
      expect(theirs, isNot(contains(first.id)));
      expect(news(Cast.anita), before);
      expect(
        family.slots(teacherId: Cast.okafor).where((x) => x.id == first.id),
        [predicate((MeetingSlot x) => !x.isBooked)],
      );
    });

    test('opening the app again tells nobody a second time', () {
      booked();
      s.directory.setActive(Cast.okafor, active: false);
      final told = news(Cast.anita);
      final saved = [for (final store in s.stores) jsonEncode(store.toJson())];
      s = demoSchool();
      for (final (i, json) in saved.indexed) {
        s.stores[i].restore(jsonDecode(json) as Map<String, Object?>);
      }
      s.directory.setActive(Cast.costa, active: false);
      expect(news(Cast.anita), told);
    });

    test('a time is free again when the family that had it has left', () {
      final slot = booked();
      s.directory.setActive(Cast.maya, active: false);
      final now = family
          .slots(teacherId: Cast.okafor)
          .firstWhere((x) => x.id == slot.id);
      expect(now.isBooked, isFalse);
      expect(news(Cast.okafor).first, contains('Maya Fernandes'));
      expect(news(Cast.okafor).first, contains('free again'));
      s.directory.setActive(Cast.maya, active: true);
      expect(
        family.slots(guardianId: Cast.anita).map((x) => x.id),
        contains(slot.id),
      );
    });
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
