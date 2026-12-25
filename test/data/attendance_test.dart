import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/school.dart';

void main() {
  late School s;
  setUp(() => s = demoSchool());

  List<AppAlert> alerts(String person) => s.inbox.forPerson(person);
  AttendanceMark? mark(String id, [DateTime? on]) =>
      s.attendance.markFor(id, on ?? tuesday);

  /// Takes 8B's register with everyone here but for [marks].
  void take([Map<String, AttendanceMark> marks = const {}]) =>
      s.attendance.take(
        classId: '8B',
        date: tuesday,
        marks: {...s.attendance.suggested('8B', tuesday), ...marks},
        by: Cast.okafor,
      );

  LeaveRequest ask(String studentId, DateTime from, [DateTime? to]) {
    final by = s.directory.student(studentId).guardianIds.first;
    s.leave.apply(
      personId: studentId,
      requestedBy: by,
      kind: LeaveKind.sick,
      from: from,
      to: to ?? from,
      reason: 'Fever',
    );
    return s.leave.madeBy(by).first;
  }

  group('changing class', () {
    test('keeps a mark from the old class, and shows it in the new one', () {
      take({Cast.maya: AttendanceMark.late});
      s.directory.moveToClass(Cast.maya, '8A');
      expect(mark(Cast.maya), AttendanceMark.late);
      final now = s.attendance.register('8A', tuesday)!;
      expect(now.marks[Cast.maya], AttendanceMark.late);
      expect(now.marks, hasLength(s.directory.studentsIn('8A').length));
      expect(
        s.attendance.register('8B', tuesday)!.marks,
        isNot(contains(Cast.maya)),
      );
    });

    test('survives a correction to either register', () {
      take({Cast.maya: AttendanceMark.late});
      s.directory.moveToClass(Cast.maya, '8A');
      s.attendance.correct(
        classId: '8B',
        date: tuesday,
        marks: s.attendance.register('8B', tuesday)!.marks,
        by: Cast.okafor,
      );
      expect(mark(Cast.maya), AttendanceMark.late);
      s.attendance.correct(
        classId: '8A',
        date: tuesday,
        marks: {
          ...s.attendance.register('8A', tuesday)!.marks,
          Cast.maya: AttendanceMark.present,
        },
        by: Cast.cho,
      );
      expect(mark(Cast.maya), AttendanceMark.present);
      // One mark for one day, wherever it was made.
      s.directory.moveToClass(Cast.maya, '8B');
      expect(mark(Cast.maya), AttendanceMark.present);
    });

    test('into a class still to be marked starts from the mark they have', () {
      final late = s.directory.students.firstWhere(
        (x) => mark(x.id) == AttendanceMark.late,
      );
      s.directory.moveToClass(late.id, '8B');
      expect(
        s.attendance.suggested('8B', tuesday)[late.id],
        AttendanceMark.late,
      );
    });

    test('a new teacher does not rewrite who took the old registers', () {
      final monday = DateTime(2026, 3, 16);
      s.directory.setHomeroom('8B', Cast.moreno);
      expect(s.attendance.register('8B', monday)!.takenBy, Cast.okafor);
    });
  });

  group('a late arrival', () {
    test('is waiting in a register that is still to be taken', () {
      s.frontDesk.logLate(Cast.maya, 'Traffic');
      expect(
        s.attendance.suggested('8B', tuesday)[Cast.maya],
        AttendanceMark.late,
      );
      expect(mark(Cast.maya), isNull);
      take();
      expect(mark(Cast.maya), AttendanceMark.late);
    });

    test('is told to the family once', () {
      s.frontDesk.logLate(Cast.maya, 'Traffic');
      final told = alerts(Cast.anita).length;
      expect(alerts(Cast.anita).first.title, 'Maya arrived late');
      take();
      expect(alerts(Cast.anita), hasLength(told));
      // The front desk cannot log the same morning twice either.
      s.frontDesk.logLate(Cast.maya, 'Traffic');
      expect(alerts(Cast.anita), hasLength(told));
      expect(
        s.frontDesk.latesOn(tuesday).where((l) => l.studentId == Cast.maya),
        hasLength(1),
      );
    });

    test('keeps who took the register, and when', () {
      final before = s.attendance.register('5A', tuesday)!;
      s.frontDesk.logLate(Cast.leo, 'Traffic');
      final after = s.attendance.register('5A', tuesday)!;
      expect(after.marks[Cast.leo], AttendanceMark.late);
      expect(after.takenBy, before.takenBy);
      expect(after.takenAt, before.takenAt);
    });

    test('is still known after the app is closed', () {
      s.frontDesk.logLate(Cast.maya, 'Traffic');
      final json = s.attendance.toJson();
      final again = demoSchool()..attendance.restore(json);
      expect(
        again.attendance.suggested('8B', tuesday)[Cast.maya],
        AttendanceMark.late,
      );
      expect(again.frontDesk.latesOn(tuesday).first.studentId, Cast.maya);
    });
  });

  group('approved leave', () {
    test('excuses a child who was marked here', () {
      take();
      final r = ask(Cast.maya, tuesday);
      s.leave.decide(r.id, approve: true);
      expect(mark(Cast.maya), AttendanceMark.excused);
      expect(
        alerts(Cast.anita).first.body,
        'Maya is marked as excused for that day.',
      );
    });

    test('excuses days from before the app kept registers', () {
      final monday = DateTime(2026, 3, 16);
      final away = s.directory.students.firstWhere(
        (x) =>
            mark(x.id, monday) == AttendanceMark.absent &&
            x.guardianIds.isNotEmpty,
      );
      final class_ = s.attendance.register(away.classId, monday)!;
      final summary = s.attendance.summary(away.id);
      s.leave.decide(ask(away.id, monday).id, approve: true);
      expect(mark(away.id, monday), AttendanceMark.excused);
      final after = s.attendance.summary(away.id);
      expect(after.absent, summary.absent - 1);
      expect(after.excused, summary.excused + 1);
      // Nobody else's mark has moved.
      expect(s.attendance.register(away.classId, monday)!.marks, {
        ...class_.marks,
        away.id: AttendanceMark.excused,
      });
    });

    test('leaves the morning a child came in after all, and says so', () {
      final r = ask(Cast.maya, tuesday, DateTime(2026, 3, 18));
      s.frontDesk.logLate(Cast.maya, 'Feeling better');
      s.leave.decide(r.id, approve: true);
      expect(
        s.attendance.suggested('8B', tuesday)[Cast.maya],
        AttendanceMark.late,
      );
      expect(
        s.attendance.suggested('8B', DateTime(2026, 3, 18))[Cast.maya],
        AttendanceMark.excused,
      );
      expect(
        alerts(Cast.anita).first.body,
        'Maya is marked as excused, except on the day they came in.',
      );
    });
  });

  test('a correction to an earlier day names the day', () {
    final monday = DateTime(2026, 3, 16);
    final marks = s.attendance.register('8B', monday)!.marks;
    s.attendance.correct(
      classId: '8B',
      date: monday,
      marks: {...marks, Cast.maya: AttendanceMark.absent},
      by: Cast.okafor,
    );
    expect(alerts(Cast.anita).first.title, 'Maya was marked absent on Monday');
  });

  test('nobody on the front desk list is absent in the demo school', () {
    final seen = {
      for (final p in s.frontDesk.passes())
        if (sameDay(p.pickupAt, tuesday)) p.studentId,
      for (final v in s.frontDesk.healthVisits())
        if (sameDay(v.at, tuesday)) v.studentId,
    };
    expect(seen, isNotEmpty);
    for (final id in seen) {
      expect(mark(id), isNot(AttendanceMark.absent), reason: id);
    }
  });

  group('a late arrival logged by mistake', () {
    late School s;
    setUp(() => s = demoSchool());
    List<String> news(String id) => [
      for (final a in s.inbox.forPerson(id)) a.title,
    ];
    String log() {
      s.frontDesk.logLate(Cast.maya, 'Overslept');
      return s.attendance.arrivalOf(Cast.maya, s.clock.today)!.id;
    }

    test('leaves the log, and the family is not told at all', () {
      final before = news(Cast.anita);
      s.frontDesk.undoLate(log());
      expect(s.attendance.arrivalOf(Cast.maya, s.clock.today), isNull);
      expect(news(Cast.anita), before);
    });

    test('puts the register back to what it said', () {
      s.attendance.take(
        classId: '8B',
        date: s.clock.today,
        marks: {
          for (final p in s.directory.studentsIn('8B'))
            p.id: p.id == Cast.maya
                ? AttendanceMark.absent
                : AttendanceMark.present,
        },
        by: Cast.okafor,
      );
      final id = log();
      expect(
        s.attendance.markFor(Cast.maya, s.clock.today),
        AttendanceMark.late,
      );
      s.frontDesk.undoLate(id);
      expect(
        s.attendance.markFor(Cast.maya, s.clock.today),
        AttendanceMark.absent,
      );
    });

    test('does not take away leave that was approved since', () {
      final today = s.clock.today;
      s.attendance.take(
        classId: '8B',
        date: today,
        marks: {
          ...s.attendance.suggested('8B', today),
          Cast.maya: AttendanceMark.absent,
        },
        by: Cast.okafor,
      );
      final id = log();
      s.leave.apply(
        personId: Cast.maya,
        requestedBy: Cast.anita,
        kind: LeaveKind.sick,
        from: today,
        to: today,
        reason: 'A fever',
      );
      final request = s.leave.madeBy(Cast.anita).first.id;
      s.leave.decide(request, approve: true);
      expect(s.attendance.markFor(Cast.maya, today), AttendanceMark.late);
      s.frontDesk.undoLate(id);
      expect(s.attendance.markFor(Cast.maya, today), AttendanceMark.excused);
      // Without the leave it is what the teacher marked.
      s.leave.reopen(request);
      expect(s.attendance.markFor(Cast.maya, today), AttendanceMark.absent);
    });

    test('is put right with a parent who had read it', () {
      final id = log();
      s.inbox.markRead(s.inbox.forPerson(Cast.anita).first.id);
      s.frontDesk.undoLate(id);
      expect(news(Cast.anita).first, 'Maya was not late');
      expect(news(Cast.anita), isNot(contains('Maya arrived late')));
    });
  });
}
