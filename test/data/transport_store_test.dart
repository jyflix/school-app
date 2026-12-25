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

    test('that is taken back reaches whoever has read it and cleared it', () {
      final (s, _) = tickingSchool(DateTime(2026, 3, 17, 14, 52));
      final t = s.transport..start('north', TripRun.afternoon);
      Trip now() => t.trip('north', TripRun.afternoon);
      void clear() => s.inbox
        ..markAllRead(Cast.anita)
        ..clearRead(Cast.anita);
      t.tickOn(now(), Cast.maya);
      clear();
      t.tickOn(now(), Cast.maya);
      expect(titles(s, Cast.anita), ['Maya is not on the bus after all']);

      t.tickOff(now(), Cast.maya);
      clear();
      t.tickOff(now(), Cast.maya);
      expect(titles(s, Cast.anita), ['Maya is still on the bus']);

      t.reportDelay(now(), 15, 'Traffic');
      clear();
      t.reportDelay(now(), 0, '');
      expect(titles(s, Cast.anita), ['The bus is back on time']);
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

  group('who is on the bus', () {
    /// The morning run, on its way since 7:02 with eight minutes between stops.
    (School, Trip Function(), void Function(String)) morning() {
      final (school, advance) = tickingSchool(DateTime(2026, 3, 17, 7, 2));
      final t = school.transport..start('north', TripRun.morning);
      Trip now() => t.trip('north', TripRun.morning);
      return (
        school,
        now,
        (stopId) {
          while (t.currentStop(now()).id != stopId) {
            t.depart(now());
            advance(const Duration(minutes: 8));
            t.arrive(now());
          }
        },
      );
    }

    test('is put right after the bus has left, and the family told once', () {
      final (s, now, driveTo) = morning();
      final t = s.transport;
      driveTo('n4');
      t.tickOn(now(), Cast.leo);
      s.inbox.markAllRead(Cast.anita);
      driveTo('n5');
      t.toggleBoarded(now(), Cast.leo);
      expect(now().boarded, isEmpty);
      expect(now().left, {Cast.leo});
      AppAlert news() => buses(s, Cast.anita).first;
      expect(titles(s, Cast.anita).where((x) => x.contains('Leo')), [
        'The bus left without Leo',
      ]);
      expect(
        news().body,
        'It left Lakeside at 7:26. '
        'The driver had marked Leo as on the bus by mistake.',
      );

      // They were on it after all, and had got on where they always do.
      t.tickOn(now(), Cast.leo, at: t.route('north').stop('n4'));
      expect(now().left, isEmpty);
      expect(titles(s, Cast.anita).where((x) => x.contains('Leo')), [
        'Leo is on the bus',
      ]);
      expect(news().body, 'Picked up at Lakeside.');
      expect(t.gotOnAt(now(), Cast.leo), DateTime(2026, 3, 17, 7, 26));
    });

    test('is noted with the stop, which is kept when the app is closed', () {
      final (s, now, driveTo) = morning();
      final t = s.transport;
      driveTo('n5');
      t.tickOn(now(), Cast.leo);
      expect(buses(s, Cast.anita).first.body, 'Picked up at Cedar Park.');
      final (other, _) = tickingSchool(DateTime(2026, 3, 17, 7, 40));
      other.transport.restore(t.toJson());
      final trip = other.transport.trip('north', TripRun.morning);
      expect(other.transport.gotOnStop(trip, Cast.leo)?.name, 'Cedar Park');
    });

    test('does not call a child left behind who was known to be away', () {
      final s = demoSchool(DateTime(2026, 3, 17, 14, 52));
      final t = s.transport..start('north', TripRun.afternoon);
      Trip now() => t.trip('north', TripRun.afternoon);
      final id = rider(s).id;
      final parent = s.directory.student(id).guardianIds.first;
      s.frontDesk.logHealthVisit(
        studentId: id,
        complaint: 'Fever',
        care: 'Rested.',
        outcome: CareOutcome.sentHome,
      );
      t
        ..tickOn(now(), id)
        ..depart(now())
        ..toggleBoarded(now(), id);
      expect(now().left, isEmpty);
      expect(t.whyAway(now(), s.directory.student(id)), 'Sent home');
      expect(titles(s, parent), isNot(contains('The bus left without')));
      expect(titles(s, parent).where((x) => x.contains('on the bus')), isEmpty);
    });

    test('nobody waits at a stop for a bus their child is already on', () {
      final (s, now, driveTo) = morning();
      s.transport
        ..tickOn(now(), Cast.leo)
        ..tickOn(now(), Cast.maya);
      driveTo('n5');
      expect(titles(s, Cast.anita), isNot(contains('Bus is one stop away')));
    });
  });

  group('a call for help is added to an open one', () {
    late School s;
    late void Function(Duration) advance;
    List<List<String>> said() => [
      for (final a in s.transport.openAlarms('north')) a.said,
    ];
    setUp(() {
      (s, advance) = tickingSchool(DateTime(2026, 3, 17, 14, 55));
      s.transport
        ..sos('north', Cast.nowak, 'At school.')
        ..sos('north', Cast.nowak, 'Someone is hurt.');
    });

    test('from the same driver', () {
      expect(said(), [
        ['At school.', 'Someone is hurt.'],
      ]);
    });

    test('but not from the driver before', () {
      final other = s.transport.route('east').driverId;
      s.transport
        ..giveRoute('north', other, by: Cast.cho)
        ..sos('north', other, 'Near Cedar Park.')
        ..sos('north', Cast.nowak, 'They called an ambulance.');
      expect(said(), [
        ['At school.', 'Someone is hurt.', 'They called an ambulance.'],
        ['Near Cedar Park.'],
      ]);
      expect(
        s.transport.lastAlarm('north', driverId: Cast.nowak)?.said.length,
        3,
      );
      expect(s.transport.lastAlarm('north', driverId: other)?.said.length, 1);

      // Each driver hears about their own.
      for (final a in s.transport.openAlarms('north')) {
        s.transport.dealWith(a.id, by: Cast.cho);
      }
      for (final (id, words) in [
        (Cast.nowak, 'At school.'),
        (other, 'Near Cedar Park.'),
      ]) {
        final news = s.inbox
            .forPerson(id)
            .where((a) => a.title == 'Dr Cho has your call for help');
        expect(news.single.body, contains(words));
      }
    });

    test('but not from the day before', () {
      advance(const Duration(hours: 16));
      s.transport.sos('north', Cast.nowak, 'At Mill Lane.');
      expect(said(), [
        ['At school.', 'Someone is hurt.'],
        ['At Mill Lane.'],
      ]);
      expect(s.transport.lastAlarm('north')?.at, s.clock.now);
    });
  });

  test('whoever read that somebody has a call for help hears it is open', () {
    final s = demoSchool();
    final t = s.transport..sos('north', Cast.nowak, 'At Lakeside.');
    final alarm = t.openAlarms('north').single;
    List<AppAlert> news(String id) => [
      for (final a in s.inbox.forPerson(id))
        if (a.about?.startsWith('${alarm.id}/') ?? false) a,
    ];
    t.dealWith(alarm.id, by: Cast.cho);
    s.inbox.markAllRead(Cast.nowak);
    t.reopenAlarm(alarm.id);
    final open = news(Cast.nowak).single;
    expect(open.read, isFalse);
    expect(open.title, 'Nobody has your call for help yet');
    // The front desk had not read that it was dealt with.
    expect(news(Cast.mbeki), isEmpty);

    // Undone twice is undone once, and the next to take it on has the last word.
    t.reopenAlarm(alarm.id);
    expect(news(Cast.nowak), hasLength(1));
    s.inbox.markAllRead(Cast.nowak);
    t.dealWith(alarm.id, by: Cast.mbeki);
    expect(news(Cast.nowak).single.title, contains('has your call for help'));
    t.reopenAlarm(alarm.id);
    expect(news(Cast.nowak), isEmpty);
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
