import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/school.dart';

void main() {
  group('demo school', () {
    final s = demoSchool();
    final people = {for (final p in s.directory.people) p.id: p};
    final subjects = {for (final x in DirectoryStore.subjects) x.id};
    final classes = {for (final c in s.directory.classes) c.id};

    void known(String? id, String where) =>
        expect(people.containsKey(id), isTrue, reason: '$where points at $id');

    test('has a demo account for every role', () {
      for (final role in Role.values) {
        final person = people[Cast.demoFor[role]];
        expect(person, isNotNull, reason: role.name);
        expect(person!.role, role);
        final account = s.session.check(
          person.email,
          SessionStore.demoPassword,
        );
        expect(account.person?.id, person.id);
      }
    });

    test('names, emails and ids are unique', () {
      expect({for (final p in people.values) p.name}, hasLength(people.length));
      expect({
        for (final p in people.values) p.email,
      }, hasLength(people.length));
    });

    test('families link both ways', () {
      for (final student in s.directory.students) {
        expect(classes, contains(student.classId));
        expect(student.guardianIds, isNotEmpty);
        for (final g in student.guardianIds) {
          known(g, student.name);
          expect(s.directory.guardian(g).childIds, contains(student.id));
        }
        if (student.routeId != null) {
          expect(
            s.transport.route(student.routeId!).stop(student.stopId),
            isNotNull,
            reason: '${student.name} at ${student.stopId}',
          );
        }
      }
      for (final g in s.directory.guardians) {
        expect(g.childIds, isNotEmpty);
        for (final c in g.childIds) {
          known(c, g.name);
        }
      }
    });

    test('nothing points at someone or something missing', () {
      for (final c in s.directory.classes) {
        for (final h in s.homework.forClass(c.id)) {
          known(h.teacherId, h.id);
          expect(subjects, contains(h.subjectId));
          expect(
            s.timetable.teacherFor(h.classId, h.subjectId),
            h.teacherId,
            reason: h.id,
          );
          for (final x in s.homework.submissionsFor(h.id)) {
            known(x.studentId, h.id);
            expect(s.directory.student(x.studentId).classId, h.classId);
            expect(x.submittedAt!.isAfter(s.clock.now), isFalse, reason: x.id);
            expect(x.submittedAt!.isBefore(h.setOn), isFalse, reason: x.id);
            if (x.score != null) expect(x.score, inInclusiveRange(0, h.points));
          }
        }
        for (final p in s.exams.papers(classId: c.id)) {
          expect(subjects, contains(p.subjectId));
          for (final id in s.exams.marksFor(p.id).keys) {
            known(id, p.id);
          }
        }
        for (final q in s.learning.quizzesFor(classId: c.id)) {
          known(q.teacherId, q.id);
          for (final question in q.questions) {
            expect(
              question.answer,
              inInclusiveRange(0, question.options.length - 1),
            );
            expect(
              question.options.toSet(),
              hasLength(question.options.length),
            );
          }
          for (final a in s.learning.attemptsFor(q.id)) {
            expect(a.answers, hasLength(q.questions.length));
            expect(a.finishedAt.isAfter(s.clock.now), isFalse);
          }
        }
      }
      for (final role in Role.values) {
        final me = Cast.demoFor[role]!;
        for (final t in s.chat.threadsFor(me)) {
          for (final m in t.memberIds) {
            known(m, t.id);
          }
          for (final m in t.messages) {
            expect(
              t.memberIds,
              contains(m.senderId),
              reason: '${t.id}: ${m.text}',
            );
            expect(m.sentAt.isAfter(s.clock.now), isFalse, reason: m.text);
          }
        }
        for (final n in s.community.noticesFor(me)) {
          known(n.authorId, n.id);
          expect(n.postedAt.isAfter(s.clock.now), isFalse, reason: n.title);
        }
        for (final a in s.inbox.forPerson(me)) {
          expect(a.at.isAfter(s.clock.now), isFalse, reason: a.title);
        }
      }
      for (final club in s.community.clubs) {
        known(club.leadId, club.name);
        expect(club.memberIds.length, lessThanOrEqualTo(club.capacity));
        for (final m in club.memberIds) {
          known(m, club.name);
        }
      }
      for (final v in s.frontDesk.visitors) {
        known(v.hostId, v.name);
      }
      for (final p in s.frontDesk.passes()) {
        known(p.studentId, p.id);
        known(p.createdBy, p.id);
      }
      for (final t in s.frontDesk.tickets()) {
        known(t.raisedBy, t.id);
      }
      for (final dishes in s.canteen.weeklyMenu.values) {
        dishes.forEach(s.canteen.dish);
      }
    });

    test('money adds up', () {
      for (final i in s.finance.invoices()) {
        final paid = s.finance
            .payments(invoiceId: i.id)
            .fold(0, (sum, p) => sum + p.amount);
        expect(paid, i.paid, reason: i.id);
        expect(i.paid, inInclusiveRange(0, i.total), reason: i.id);
      }
      for (final p in s.finance.payments()) {
        expect(p.paidAt.isAfter(s.clock.now), isFalse, reason: p.id);
      }
      for (final student in s.directory.students) {
        expect(s.canteen.balance(student.id), greaterThanOrEqualTo(0));
      }
    });

    test('no lunch order clashes with an allergy', () {
      for (final student in s.directory.students) {
        final order = s.canteen.orderFor(student.id, s.clock.today);
        for (final id in order?.dishIds ?? const <String>[]) {
          expect(s.canteen.conflicts(s.canteen.dish(id), student.id), isEmpty);
        }
      }
    });

    test('the library never lends more than it owns', () {
      for (final b in s.library.books) {
        expect(
          s.library.available(b.id),
          inInclusiveRange(0, b.copies),
          reason: b.title,
        );
      }
      for (final l in s.library.openLoans) {
        known(l.personId, l.id);
        s.library.book(l.bookId);
      }
    });

    test('buses have room for everyone', () {
      for (final r in s.transport.routes) {
        known(r.driverId, r.name);
        expect(
          s.transport.riders(r.id).length,
          lessThanOrEqualTo(r.capacity),
          reason: r.name,
        );
        expect(s.transport.riders(r.id), isNotEmpty);
      }
    });

    test('leaves work for each demo account to do', () {
      expect(s.homework.openFor(Cast.maya), isNotEmpty);
      expect(s.homework.toMark(Cast.okafor).length, greaterThan(10));
      expect(s.attendance.register('8B', s.clock.today), isNull);
      expect(s.attendance.registersTaken(s.clock.today), 7);
      expect(s.leave.pendingFor(Cast.okafor), isNotEmpty);
      expect(s.leave.pendingFor(Cast.cho), isNotEmpty);
      expect(s.finance.unpaidFor(Cast.maya), isNotEmpty);
      expect(s.family.unsigned(Cast.maya), isNotEmpty);
      expect(s.family.unsigned(Cast.leo), isNotEmpty);
      expect(s.library.overdue, isNotEmpty);
      expect(s.frontDesk.inside, isNotEmpty);
      expect(
        s.learning.doubts(teacherId: Cast.okafor).where((d) => !d.isAnswered),
        isNotEmpty,
      );
      expect(s.timetable.covers.where((c) => !c.isAssigned), isNotEmpty);
      for (final role in Role.values) {
        expect(
          s.inbox.unread(Cast.demoFor[role]!),
          greaterThan(0),
          reason: role.name,
        );
        expect(
          s.chat.threadsFor(Cast.demoFor[role]!),
          isNotEmpty,
          reason: role.name,
        );
      }
    });
  });

  test('opens on any day of the year, at any hour', () {
    const hours = [0, 6, 8, 10, 15, 23];
    // Every third day of a leap year, plus the days either side of each month.
    final days = {
      for (var day = 0; day < 366; day += 3) DateTime(2028, 1, 1 + day),
      for (var month = 1; month <= 12; month++) ...{
        DateTime(2028, month),
        DateTime(2028, month + 1, 0),
      },
    };
    final watch = Stopwatch();
    final took = <int>[];
    for (final (i, day) in days.indexed) {
      watch
        ..reset()
        ..start();
      final moment = day.add(
        Duration(hours: hours[i % hours.length], minutes: 17),
      );
      final s = demoSchool(moment);
      for (final role in Role.values) {
        s.session.signInAs(Cast.demoFor[role]!);
        final focus = s.session.focusStudent;
        s.timetable.classDay(focus.classId, s.clock.today);
        s.attendance.summary(focus.id);
        s.community.eventsFor(s.session.me.id);
      }
      took.add(watch.elapsedMilliseconds);
      for (final p in s.finance.payments()) {
        expect(p.paidAt.isAfter(moment), isFalse, reason: '$moment ${p.id}');
      }
      for (final v in s.frontDesk.visitors) {
        expect(
          v.arrivedAt.isAfter(moment),
          isFalse,
          reason: '$moment ${v.name}',
        );
        if (v.leftAt != null) {
          expect(
            v.leftAt!.isBefore(v.arrivedAt),
            isFalse,
            reason: '$moment ${v.name}',
          );
        }
      }
    }
    // Starting up has to feel instant on a phone. The best time counts, because
    // the machine that runs this may be busy with something else.
    expect(took.reduce(math.min), lessThan(250));
  });
}
