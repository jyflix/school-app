import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/school.dart';

/// Who is told what about a bus, and when it is said to come.
void main() {
  List<AppAlert> buses(School s, String id) => [
    for (final a in s.inbox.forPerson(id))
      if (a.kind == AlertKind.bus && sameDay(a.at, s.clock.today)) a,
  ];
  List<String> titles(School s, String id) => [
    for (final a in buses(s, id)) a.title,
  ];

  /// Someone on the north loop who is in school and rides alone in the family.
  Student rider(School s, {int skip = 0}) => s.transport
      .riders('north')
      .where(
        (r) =>
            r.id != Cast.maya &&
            r.id != Cast.leo &&
            s.attendance.markFor(r.id, s.clock.today) ==
                AttendanceMark.present &&
            s.frontDesk.passes(studentId: r.id).isEmpty &&
            s.directory.childrenOf(r.guardianIds.first).length == 1,
      )
      .elementAt(skip);

  group('a child who is not on the run', () {
    void sendHome(School s, String id) => s.frontDesk.logHealthVisit(
      studentId: id,
      complaint: 'Fever',
      care: 'Rested.',
      outcome: CareOutcome.sentHome,
    );
    void collect(School s, String id) => s.frontDesk.release(
      s.frontDesk
          .createPass(
            studentId: id,
            createdBy: s.directory.student(id).guardianIds.first,
            pickupBy: 'Rosa',
            relation: 'Aunt',
            pickupAt: s.clock.now,
            reason: 'Dentist',
          )
          .id,
    );
    void absent(School s, String id) => s.attendance.take(
      classId: s.directory.student(id).classId,
      date: s.clock.today,
      marks: {id: AttendanceMark.absent},
      by: Cast.okafor,
    );
    void skip(School s, String id) => s.transport.setTravelling(
      s.transport.trip('north', TripRun.afternoon),
      id,
      travelling: false,
      by: s.directory.student(id).guardianIds.first,
    );

    for (final (name, away) in [
      ('sent home sick', sendHome),
      ('collected early', collect),
      ('marked absent', absent),
      ('taken off the bus by a parent', skip),
    ]) {
      test('$name: the family hears nothing more about the bus', () {
        final (s, advance) = tickingSchool(DateTime(2026, 3, 17, 14, 30));
        final t = s.transport;
        final child = rider(s);
        final other = rider(s, skip: 1);
        away(s, child.id);
        final parent = child.guardianIds.first;
        final before = titles(s, parent);
        advance(const Duration(minutes: 22));
        Trip now() => t.trip('north', TripRun.afternoon);
        t.start('north', TripRun.afternoon);
        t.reportDelay(now(), 10, 'Traffic');
        for (final r in t.riders('north')) {
          if (r.id != child.id) t.tickOn(now(), r.id);
        }
        while (!t.isLastStop(now())) {
          t
            ..depart(now())
            ..arrive(now());
        }
        expect(titles(s, parent), before);
        expect(
          titles(s, other.guardianIds.first),
          containsAll([
            'The bus home is boarding',
            'Bus running 10 min late',
            'Bus is one stop away',
          ]),
        );
      });
    }

    test('unless they had leave and came in after all', () {
      final s = demoSchool(DateTime(2026, 3, 17, 14, 52));
      final trip = s.transport.trip('north', TripRun.afternoon);
      final maya = s.directory.student(Cast.maya);
      s.attendance.excuse(Cast.maya, s.clock.today, s.clock.today);
      expect(s.transport.whyAway(trip, maya), 'On leave today');
      s.attendance.logLate(Cast.maya, 'The dentist was quick');
      expect(s.transport.whyAway(trip, maya), isNull);
    });

    test('on approved leave, before anybody takes the register', () {
      final (s, _) = tickingSchool(DateTime(2026, 3, 17, 14, 52));
      expect(s.attendance.markFor(Cast.maya, s.clock.today), isNull);
      s.attendance.excuse(Cast.maya, s.clock.today, s.clock.today);
      // Leo is in school, but is not on the bus either.
      s.transport.setTravelling(
        s.transport.trip('north', TripRun.afternoon),
        Cast.leo,
        travelling: false,
        by: Cast.anita,
      );
      s.transport.start('north', TripRun.afternoon);
      expect(
        titles(s, Cast.anita),
        isNot(contains('The bus home is boarding')),
      );
    });
  });

  test('a child nobody came to collect is expected on the bus again', () {
    final (s, advance) = tickingSchool(DateTime(2026, 3, 17, 13));
    final t = s.transport;
    final child = rider(s);
    s.frontDesk.createPass(
      studentId: child.id,
      createdBy: child.guardianIds.first,
      pickupBy: 'Rosa',
      relation: 'Aunt',
      pickupAt: s.clock.now.add(const Duration(minutes: 30)),
      reason: 'Dentist',
    );
    String? why() => t.whyAway(t.trip('north', TripRun.afternoon), child);
    expect(why(), 'Being collected');
    advance(const Duration(minutes: 100));
    expect(why(), isNull);
  });

  group('when the bus comes', () {
    test('a delay reported on the road moves the minutes', () {
      final (s, _) = tickingSchool(DateTime(2026, 3, 17, 6, 58));
      final t = s.transport..start('north', TripRun.morning);
      Trip now() => t.trip('north', TripRun.morning);
      t.depart(now());
      expect(t.minutesTo(now(), 'n4'), 25);
      t.reportDelay(now(), 15, 'Roadworks');
      expect(t.minutesTo(now(), 'n4'), 40);
      expect(t.minutesTo(now(), 'n2'), 23);
      t.reportDelay(now(), 0, '');
      expect(t.minutesTo(now(), 'n4'), 25);
    });

    test('a bus that is as late as reported is not made later again', () {
      final (s, advance) = tickingSchool(DateTime(2026, 3, 17, 7, 2));
      final t = s.transport..start('north', TripRun.morning);
      Trip now() => t.trip('north', TripRun.morning);
      t
        ..depart(now())
        ..reportDelay(now(), 15, 'Roadworks');
      advance(const Duration(minutes: 23));
      t.arrive(now());
      // 7:25 at Orchard Road, so Lakeside at 7:42 instead of 7:27.
      expect(t.minutesTo(now(), 'n4'), 17);
      // Nobody said so, but it is later still by now.
      advance(const Duration(minutes: 5));
      expect(t.minutesTo(now(), 'n4'), 17);
    });
  });

  group('news', () {
    test('about another day names the day', () {
      final (s, _) = tickingSchool(DateTime(2026, 3, 17, 17, 30));
      void off(DateTime date) => s.transport.setTravelling(
        s.transport.trip('north', TripRun.morning, date: date),
        Cast.maya,
        travelling: false,
        by: Cast.anita,
      );
      off(DateTime(2026, 3, 18));
      expect(buses(s, Cast.nowak).first.body, contains('tomorrow morning'));
      off(DateTime(2026, 3, 23));
      expect(buses(s, Cast.nowak).first.body, contains('Monday morning'));
    });

    test('of a delay and of their own travel reaches the student', () {
      final (s, _) = tickingSchool(DateTime(2026, 3, 17, 14, 50));
      final t = s.transport..start('north', TripRun.afternoon);
      Trip now() => t.trip('north', TripRun.afternoon);
      t.reportDelay(now(), 15, 'Roadworks');
      expect(titles(s, Cast.maya).first, 'Bus running 15 min late');
      t.setTravelling(now(), Cast.maya, travelling: false, by: Cast.anita);
      expect(titles(s, Cast.maya).first, startsWith('You are not'));
      // Whoever said so knows.
      expect(titles(s, Cast.anita).first, isNot(contains('not taking')));
    });

    test('of a tick that was a mistake is taken back', () {
      final (s, _) = tickingSchool(DateTime(2026, 3, 17, 14, 52));
      final t = s.transport..start('north', TripRun.afternoon);
      Trip now() => t.trip('north', TripRun.afternoon);
      t.tickOn(now(), Cast.maya);
      expect(titles(s, Cast.anita).first, 'Maya is on the bus');
      t.tickOn(now(), Cast.maya);
      expect(titles(s, Cast.anita), isNot(contains('Maya is on the bus')));

      // Somebody who has read it already is told.
      t.tickOn(now(), Cast.maya);
      s.inbox.markAllRead(Cast.anita);
      t.tickOn(now(), Cast.maya);
      expect(titles(s, Cast.anita).first, 'Maya is not on the bus after all');

      t
        ..tickOn(now(), Cast.maya)
        ..tickOff(now(), Cast.maya);
      expect(titles(s, Cast.anita).first, 'Maya got off the bus');
      t.tickOff(now(), Cast.maya);
      expect(titles(s, Cast.anita), isNot(contains('Maya got off the bus')));
    });

    test('of a delay is there once, however often it changes', () {
      final (s, _) = tickingSchool(DateTime(2026, 3, 17, 14, 52));
      final t = s.transport..start('north', TripRun.afternoon);
      Trip now() => t.trip('north', TripRun.afternoon);
      List<String> late() => [
        for (final a in titles(s, Cast.anita))
          if (a.contains('late')) a,
      ];
      t
        ..reportDelay(now(), 5, 'Traffic')
        ..reportDelay(now(), 15, 'Traffic')
        ..reportDelay(now(), 15, 'Traffic');
      expect(late(), ['Bus running 15 min late']);
      s.inbox.markAllRead(Cast.anita);
      t.reportDelay(now(), 0, '');
      expect(late(), isEmpty);
      expect(titles(s, Cast.anita).first, 'The bus is back on time');
    });

    test('that is taken back reaches whoever read an earlier word of it', () {
      final (s, _) = tickingSchool(DateTime(2026, 3, 17, 14, 52));
      final t = s.transport..start('north', TripRun.afternoon);
      Trip now() => t.trip('north', TripRun.afternoon);
      t.reportDelay(now(), 15, 'Traffic');
      s.inbox.markAllRead(Cast.anita);
      t
        ..reportDelay(now(), 10, 'Traffic')
        ..reportDelay(now(), 0, '');
      expect(titles(s, Cast.anita).first, 'The bus is back on time');
    });

    test('that the bus left without a child goes when the child is on it', () {
      final (s, _) = tickingSchool(DateTime(2026, 3, 17, 14, 52));
      final t = s.transport..start('north', TripRun.afternoon);
      Trip now() => t.trip('north', TripRun.afternoon);
      t.leaveWithout(now(), [Cast.maya]);
      expect(titles(s, Cast.anita).first, 'The bus left without Maya');
      t.tickOn(now(), Cast.maya);
      expect(titles(s, Cast.anita).first, 'Maya is on the bus');
      expect(
        titles(s, Cast.anita),
        isNot(contains('The bus left without Maya')),
      );
    });

    test('of a child the driver leaves off the run reaches the family', () {
      final (s, _) = tickingSchool(DateTime(2026, 3, 17, 14, 52));
      final t = s.transport..start('north', TripRun.afternoon);
      t.setTravelling(
        t.trip('north', TripRun.afternoon),
        Cast.maya,
        travelling: false,
        by: Cast.nowak,
      );
      expect(titles(s, Cast.anita).first, 'Maya is not taking the bus');
      expect(titles(s, Cast.nowak), isEmpty);
    });

    test('of a fault that is mended is taken back', () {
      final (s, _) = tickingSchool();
      void check({required bool brakes}) => s.transport.saveCheck(
        VehicleCheck(
          routeId: 'north',
          date: s.clock.now,
          passed: {
            for (final item in TransportStore.checklist)
              item: item != 'Brakes' || brakes,
          },
          fuelPercent: 60,
          odometer: 84260,
        ),
      );
      check(brakes: false);
      expect(titles(s, Cast.cho).first, 'North loop failed its check');
      check(brakes: true);
      expect(
        titles(s, Cast.cho),
        isNot(contains('North loop failed its check')),
      );
    });
  });

  test('a family’s no survives a slip of the driver’s finger', () {
    final (s, _) = tickingSchool(DateTime(2026, 3, 17, 14, 52));
    final t = s.transport..start('north', TripRun.afternoon);
    Trip now() => t.trip('north', TripRun.afternoon);
    t
      ..setTravelling(now(), Cast.maya, travelling: false, by: Cast.anita)
      ..tickOn(now(), Cast.maya)
      ..tickOn(now(), Cast.maya);
    expect(now().skipped, {Cast.maya});
  });
}
