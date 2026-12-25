import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/school.dart';

/// Where a student is: the one answer that every page shows. Leo came by bus at
/// 7:47 and was marked present at 8:09.
void main() {
  late School s;
  late void Function(Duration) advance;
  void open([int hour = 9, int minute = 40]) =>
      (s, advance) = tickingSchool(DateTime(2026, 3, 17, hour, minute));
  setUp(open);

  DateTime clock(int hour, int minute) => DateTime(2026, 3, 17, hour, minute);
  void at(int hour, int minute) =>
      advance(clock(hour, minute).difference(s.clock.now));

  Whereabouts leo() => s.transport.whereabouts(Cast.leo);
  void rest() => s.frontDesk.logHealthVisit(
    studentId: Cast.leo,
    complaint: 'Stomach ache',
    care: 'Water.',
    outcome: CareOutcome.resting,
  );
  HealthVisit visit() => s.frontDesk.healthVisits(studentId: Cast.leo).first;
  void becomes(CareOutcome outcome) =>
      s.frontDesk.updateOutcome(visit().id, outcome);
  void collect() => s.frontDesk.release(
    s.frontDesk
        .createPass(
          studentId: Cast.leo,
          createdBy: Cast.anita,
          pickupBy: 'Rosa Fernandes',
          relation: 'Aunt',
          pickupAt: s.clock.now,
          reason: 'Dentist.',
        )
        .id,
  );
  void mark(AttendanceMark mark) => s.attendance.correct(
    classId: '5A',
    date: s.clock.today,
    marks: {...s.attendance.register('5A', s.clock.now)!.marks, Cast.leo: mark},
    by: Cast.diallo,
  );
  int newsFor(String person) => s.inbox.forPerson(person).length;

  test('the last thing that happened wins, all through a day', () {
    expect(leo(), isA<InSchool>());
    rest();
    expect(leo(), isA<InSickBay>());
    at(10, 0);
    becomes(CareOutcome.backToClass);
    expect(
      leo(),
      isA<InSchool>()
          .having((w) => w.at, 'at', clock(10, 0))
          .having((w) => w.from, 'from', isA<InSickBay>()),
    );
    at(10, 24);
    collect();
    expect(leo(), isA<Collected>().having((w) => w.at, 'at', clock(10, 24)));
    at(12, 44);
    s.frontDesk.logLate(Cast.leo, 'Appointment');
    expect(
      leo(),
      isA<InSchool>()
          .having((w) => w.at, 'at', clock(12, 44))
          .having((w) => w.from, 'from', isA<Collected>()),
    );
    at(13, 0);
    rest();
    expect(leo(), isA<InSickBay>());
    at(13, 30);
    becomes(CareOutcome.sentHome);
    expect(leo(), isA<SentHome>().having((w) => w.at, 'at', clock(13, 30)));
    // And the day after, none of it counts.
    advance(const Duration(days: 1));
    expect(leo(), isA<InSchool>().having((w) => w.at, 'at', isNull));
    expect(
      s.transport.whereabouts(Cast.leo, on: clock(12, 0)),
      isA<SentHome>(),
    );
  });

  test('a visit that is only tidied up later does not bring them back', () {
    rest();
    at(10, 24);
    collect();
    final before = newsFor(Cast.anita);
    at(11, 0);
    for (final o in [CareOutcome.backToClass, CareOutcome.sentHome]) {
      becomes(o);
      expect(visit().outcome, o);
      expect(leo(), isA<Collected>());
    }
    expect(newsFor(Cast.anita), before, reason: 'they have him');
  });

  group('the register', () {
    test('has the last word on who is missing', () {
      rest();
      at(9, 50);
      becomes(CareOutcome.backToClass);
      // Leo never got to class.
      at(10, 0);
      mark(AttendanceMark.absent);
      expect(
        leo(),
        isA<Away>()
            .having((w) => w.mark, 'mark', AttendanceMark.absent)
            .having((w) => w.at, 'at', clock(10, 0)),
      );
      at(10, 10);
      rest();
      expect(leo(), isA<InSickBay>(), reason: 'there he is');
      at(10, 30);
      becomes(CareOutcome.backToClass);
      expect(leo(), isA<InSchool>());
    });

    test('does not bring back a child who has left', () {
      collect();
      at(10, 30);
      mark(AttendanceMark.late);
      expect(leo(), isA<Collected>());
    });

    test('is as it was once leave that was a mistake is taken back', () {
      mark(AttendanceMark.absent);
      at(10, 0);
      s.leave.apply(
        personId: Cast.leo,
        requestedBy: Cast.anita,
        kind: LeaveKind.sick,
        from: s.clock.today,
        to: s.clock.today,
        reason: 'A cold.',
      );
      final request = s.leave.madeBy(Cast.anita).first;
      at(10, 5);
      s.leave.decide(request.id, approve: true);
      expect(
        leo(),
        isA<Away>()
            .having((w) => w.mark, 'mark', AttendanceMark.excused)
            .having((w) => w.at, 'at', clock(10, 5)),
      );
      at(10, 6);
      s.leave.reopen(request.id);
      expect(
        leo(),
        isA<Away>()
            .having((w) => w.mark, 'mark', AttendanceMark.absent)
            .having((w) => w.at, 'at', clock(10, 6)),
      );
    });

    test('keeps when a mark was changed, also when the app is closed', () {
      at(10, 0);
      mark(AttendanceMark.absent);
      final (other, _) = tickingSchool(clock(10, 5));
      other.attendance.restore(s.attendance.toJson());
      expect(
        other.attendance.standingSince(Cast.leo, clock(10, 5)),
        clock(10, 0),
      );
    });
  });

  group('the bus', () {
    Trip trip(TripRun run) => s.transport.trip('north', run);

    test('has a child on it who is late for the register', () {
      open(7, 2);
      final t = s.transport
        ..start('north', TripRun.morning)
        ..tickOn(s.transport.trip('north', TripRun.morning), Cast.leo);
      expect(leo(), isA<OnBus>());
      at(8, 14);
      s.attendance.take(
        classId: '5A',
        date: s.clock.today,
        marks: {
          for (final x in s.directory.studentsIn('5A'))
            x.id: x.id == Cast.leo
                ? AttendanceMark.absent
                : AttendanceMark.present,
        },
        by: Cast.diallo,
      );
      expect(leo(), isA<OnBus>());
      at(8, 30);
      while (!t.isLastStop(trip(TripRun.morning))) {
        t
          ..depart(trip(TripRun.morning))
          ..arrive(trip(TripRun.morning));
      }
      t.finish(trip(TripRun.morning));
      expect(leo(), isA<InSchool>().having((w) => w.at, 'at', clock(8, 30)));
      expect(
        t.whyAway(trip(TripRun.afternoon), s.directory.student(Cast.leo)),
        isNull,
      );
    });

    test('left without a child, until they turn up in class', () {
      open(7, 2);
      final t = s.transport..start('north', TripRun.morning);
      while (t.currentStop(trip(TripRun.morning)).id != 'n4') {
        t
          ..depart(trip(TripRun.morning))
          ..arrive(trip(TripRun.morning));
      }
      t.leaveWithout(trip(TripRun.morning), [Cast.leo]);
      t.depart(trip(TripRun.morning));
      expect(leo(), isA<MissedBus>());
      at(8, 20);
      s.attendance.take(
        classId: '5A',
        date: s.clock.today,
        marks: {
          for (final x in s.directory.studentsIn('5A'))
            x.id: AttendanceMark.present,
        },
        by: Cast.diallo,
      );
      expect(leo(), isA<InSchool>());
    });

    test('takes them home, whatever is written down at school after', () {
      open(14, 30);
      rest();
      at(14, 52);
      final t = s.transport..start('north', TripRun.afternoon);
      t.tickOn(trip(TripRun.afternoon), Cast.leo);
      expect(leo(), isA<OnBus>());
      at(15, 10);
      final before = newsFor(Cast.anita);
      becomes(CareOutcome.backToClass);
      expect(newsFor(Cast.anita), before, reason: 'there are no classes now');
      expect(leo(), isA<OnBus>());
      t
        ..depart(trip(TripRun.afternoon))
        ..arrive(trip(TripRun.afternoon))
        ..tickOff(trip(TripRun.afternoon), Cast.leo);
      expect(leo(), isA<OffBus>().having((w) => w.at, 'at', clock(15, 10)));
    });

    test('is not waited for by a child who got on another', () {
      open(14, 52);
      final t = s.transport
        ..start('north', TripRun.afternoon)
        ..start('east', TripRun.afternoon);
      t.tickOn(t.trip('east', TripRun.afternoon), Cast.leo);
      final leoHimself = s.directory.student(Cast.leo);
      expect(t.whyAway(trip(TripRun.afternoon), leoHimself), 'On another bus');
      expect(t.expected(trip(TripRun.afternoon)), isNot(contains(leoHimself)));
    });
  });

  test('a child sent home has no more school day to plan for', () {
    rest();
    expect(s.transport.staysUntil(Cast.leo, s.clock.today, 12 * 60), isTrue);
    becomes(CareOutcome.sentHome);
    expect(s.transport.staysUntil(Cast.leo, s.clock.today, 12 * 60), isFalse);
  });

  test('what the front desk saw survives closing the app', () {
    rest();
    at(11, 40);
    becomes(CareOutcome.sentHome);
    at(12, 44);
    s.frontDesk.logLate(Cast.leo, '');
    final saved = s.frontDesk.toJson();
    final (other, _) = tickingSchool(clock(12, 45));
    other.frontDesk.restore(saved);
    expect(
      other.transport.whereabouts(Cast.leo),
      isA<InSchool>().having((w) => w.from?.at, 'sent home at', clock(11, 40)),
    );

    // Saved by an app that did not know when a child was sent home.
    final visits = saved['visits']! as List;
    saved
      ..remove('returns')
      ..['visits'] = [
        for (final v in visits) {...(v as Json)}..remove('outcomeAt'),
      ];
    other.frontDesk.restore(saved);
    expect(
      other.transport.whereabouts(Cast.leo),
      isA<SentHome>().having((w) => w.at, 'at', clock(9, 40)),
    );
  });
}
