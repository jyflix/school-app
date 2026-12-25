import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';

/// Buses, the front desk and the library, a while after the fact: what is still
/// said, and to whom.
void main() {
  setUpAll(loadAppFonts);

  Future<void> tap(WidgetTester tester, Finder finder, [int ms = 1200]) async {
    await tester.ensureVisible(finder.last);
    await settle(tester, 300);
    await tester.tap(finder.last);
    await settle(tester, ms);
  }

  /// Opens a page as [who], on a phone unless told otherwise.
  Future<void> open(
    WidgetTester tester,
    School s,
    Feature feature,
    String who, {
    String? arg,
    Size size = Screens.phone,
    double textScale = 1,
  }) async {
    useScreen(tester, size);
    s.session.signInAs(who);
    await pumpPage(
      tester,
      s,
      appPages.build(feature, arg),
      role: s.session.role,
      textScale: textScale,
    );
    await settle(tester);
  }

  List<String> titles(School s, String who) => [
    for (final a in s.inbox.forPerson(who)) a.title,
  ];

  group('a visit to the sick bay', () {
    late School s;
    late void Function(Duration) advance;
    void at(int hour, int minute) =>
        advance(DateTime(2026, 3, 17, hour, minute).difference(s.clock.now));

    setUp(() {
      (s, advance) = tickingSchool(DateTime(2026, 3, 17, 13, 40));
      s.frontDesk.logHealthVisit(
        studentId: Cast.leo,
        complaint: 'Stomach ache',
        care: 'Rest.',
        outcome: CareOutcome.resting,
      );
    });

    testWidgets('closed once the bus has the child is news to nobody', (
      tester,
    ) async {
      at(14, 52);
      final t = s.transport..start('north', TripRun.afternoon);
      t.tickOn(t.trip('north', TripRun.afternoon), Cast.leo);
      at(15, 30);
      final parent = titles(s, Cast.anita);
      final teacher = titles(s, Cast.diallo);
      await open(tester, s, Feature.health, Cast.mbeki);
      await tap(tester, find.text('Leo Fernandes').first);
      await tap(tester, find.text('Sent home'));

      final visit = s.frontDesk.healthVisits(studentId: Cast.leo).first;
      expect(visit.outcome, CareOutcome.sentHome);
      expect(titles(s, Cast.anita), parent);
      expect(titles(s, Cast.diallo), teacher);
      expect(t.whereabouts(Cast.leo), isA<OnBus>());
    });

    testWidgets('that nobody closed ends with the school day', (tester) async {
      await open(tester, s, Feature.today, Cast.anita);
      s.session.pickChild(Cast.leo);
      await settle(tester, 1500);
      expect(find.text('In the sick bay'), findsWidgets);
      at(19, 54);
      s.clock.wake();
      await settle(tester, 1500);
      expect(find.text('In the sick bay'), findsNothing);
      expect(find.text('School is over'), findsWidgets);
      expect(
        find.text('Was in the sick bay from 1:40 pm. Stomach ache.'),
        findsOneWidget,
      );
    });
  });

  group('a stop', () {
    testWidgets('where every child is away has nobody to tick', (tester) async {
      final s = demoSchool(DateTime(2026, 3, 17, 7));
      final t = s.transport;
      Trip run() => t.trip('north', TripRun.morning);
      for (final r in t.riders('north', stopId: t.stopsFor(run()).first.id)) {
        t.setTravelling(
          run(),
          r.id,
          travelling: false,
          by: r.guardianIds.first,
        );
      }
      t.start('north', TripRun.morning);
      await open(tester, s, Feature.trip, Cast.nowak);
      expect(find.text('Nobody gets on here today'), findsOneWidget);
      expect(find.text('Everyone is on'), findsNothing);
    });

    testWidgets('that is the last one names who is still on', (tester) async {
      final s = demoSchool(DateTime(2026, 3, 17, 15, 2));
      final t = s.transport;
      Trip run() => t.trip('north', TripRun.afternoon);
      t.start('north', TripRun.afternoon);
      for (final r in t.expected(run())) {
        t.tickOn(run(), r.id);
      }
      while (!t.isLastStop(run())) {
        t
          ..depart(run())
          ..arrive(run());
      }
      final on = [for (final r in t.onBoard(run())) r.firstName];
      expect(on.length, greaterThan(4));
      await open(tester, s, Feature.trip, Cast.nowak);
      final words = find.textContaining('still on the bus');
      await tester.scrollUntilVisible(words, 300);
      expect(
        tester.widget<Text>(words).data,
        '${on[0]}, ${on[1]}, ${on[2]} and ${on.length - 3} more are still on '
        'the bus',
      );
    });
  });

  group('a call for help', () {
    testWidgets('the day after another shows the driver that it was heard', (
      tester,
    ) async {
      final (s, advance) = tickingSchool(DateTime(2026, 3, 17, 14, 55));
      s.transport.sos('north', Cast.nowak, 'At school.');
      advance(const Duration(hours: 16, minutes: 5));
      s.transport.start('north', TripRun.morning);
      await open(tester, s, Feature.trip, Cast.nowak);
      expect(find.text('Press and hold'), findsOneWidget);
      s.transport.sos('north', Cast.nowak, 'At Mill Lane.');
      await settle(tester);
      expect(find.text('Office told 7:00 am'), findsOneWidget);
    });

    testWidgets('from each of two drivers has a way to call them both', (
      tester,
    ) async {
      final s = demoSchool(DateTime(2026, 3, 17, 14, 55));
      final other = s.transport.route('east').driverId;
      s.transport
        ..sos('north', Cast.nowak, 'At school.')
        ..giveRoute('north', other, by: Cast.cho);
      await open(tester, s, Feature.transport, Cast.cho, arg: 'north');
      expect(find.text('2:55 pm. At school.'), findsOneWidget);
      expect(find.text('Call Mr Nowak'), findsOneWidget);
      expect(find.text('Call Ms Siddiqui'), findsNothing);

      s.transport.sos('north', other, 'Near Cedar Park.');
      await settle(tester);
      expect(find.text('2:55 pm, Mr Nowak. At school.'), findsOneWidget);
      expect(
        find.text('2:55 pm, Ms Siddiqui. Near Cedar Park.'),
        findsOneWidget,
      );
      expect(find.text('Call Mr Nowak'), findsOneWidget);
      expect(find.text('Call Ms Siddiqui'), findsOneWidget);
    });
  });

  group('the library', () {
    const hound = 'bk-hound';
    const ready = 'The Hound of the Baskervilles is ready';
    Finder more() => find.bySemanticsLabel(RegExp('^More, Copies'));

    testWidgets('lists nobody who has left among those waiting', (
      tester,
    ) async {
      final s = demoSchool();
      await open(tester, s, Feature.reservations, Cast.duarte);
      expect(find.textContaining('Maya Fernandes'), findsOneWidget);
      s.directory.setActive(Cast.maya, active: false);
      await settle(tester);
      expect(find.textContaining('Maya Fernandes'), findsNothing);
      expect(find.textContaining('Yusuf Meyer'), findsOneWidget);
    });

    testWidgets('asks before another number of copies or kind is lost', (
      tester,
    ) async {
      final s = demoSchool();
      await open(tester, s, Feature.books, Cast.duarte, arg: hound);
      Future<void> change(Finder Function()? what) async {
        await tap(tester, find.text('Change'), 1800);
        if (what != null) await tap(tester, what());
        await tap(tester, roundButton('Back'));
      }

      await change(null);
      expect(find.text('Leave without finishing?'), findsNothing);
      for (final what in [more, () => find.text('Poetry')]) {
        await change(what);
        expect(find.text('Leave without finishing?'), findsOneWidget);
        await tap(tester, find.text('Leave'));
      }
      expect(find.text('Save changes'), findsNothing);
      expect(s.library.book(hound).copies, 1);
    });

    testWidgets('takes back a change that was a slip, with the copy it gave', (
      tester,
    ) async {
      final s = demoSchool();
      final before = titles(s, Cast.maya);
      await open(tester, s, Feature.books, Cast.duarte, arg: hound);
      await tap(tester, find.text('Change'), 1800);
      await tap(tester, more());
      await tap(tester, find.text('Save changes'));
      expect(s.library.book(hound).copies, 2);
      expect(titles(s, Cast.maya), [ready, ...before]);

      await tap(tester, find.text('Undo'));
      expect(s.library.book(hound).copies, 1);
      expect(s.library.reservationOf(hound, Cast.maya)!.ready, isFalse);
      expect(titles(s, Cast.maya), before);
    });
  });
}
