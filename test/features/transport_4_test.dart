import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/transport/transport.dart';

import '../support/harness.dart';

/// Families, the office, and what the store remembers about a run.
void main() {
  setUpAll(loadAppFonts);

  group('families', () {
    testWidgets('a parent says the child is not taking the bus', (
      tester,
    ) async {
      final school = demoSchool();
      final t = school.transport;
      await _show(tester, school, Feature.bus, Cast.anita);
      expect(find.text('Maya gets off at Lakeside'), findsOneWidget);
      // Nobody noted when Maya got on this morning, so no time is made up.
      expect(find.textContaining('got on at'), findsNothing);
      expect(
        find.text('Reached school at 7:47 am this morning.'),
        findsOneWidget,
      );

      final row = find.text('Maya takes the bus this afternoon');
      await tester.ensureVisible(row);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(row);
      await settle(tester, 800);
      expect(t.trip('north', TripRun.afternoon).skipped, {Cast.maya});
      expect(find.text('Maya is not on this bus'), findsOneWidget);
      final told = school.inbox.forPerson(Cast.nowak).first;
      expect(told.title, 'Maya Fernandes is not taking the bus');
      expect(told.link, 'riders');

      // The driver sees it before setting off.
      await _show(tester, school, Feature.trip, Cast.nowak);
      expect(
        find.textContaining(RegExp('Maya.* not travelling')),
        findsOneWidget,
      );

      await _show(tester, school, Feature.bus, Cast.anita);
      final again = find.text('Maya takes the bus this afternoon');
      await tester.ensureVisible(again);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(again);
      await settle(tester, 800);
      expect(t.trip('north', TripRun.afternoon).skipped, isEmpty);
      expect(
        school.inbox.forPerson(Cast.nowak).first.title,
        'Maya Fernandes is taking the bus after all',
      );
    });

    testWidgets('a student sees their own bus, without the switch', (
      tester,
    ) async {
      final school = demoSchool();
      await _show(tester, school, Feature.bus, Cast.maya);
      expect(find.text('You get off at Lakeside'), findsOneWidget);
      expect(find.textContaining('takes the bus'), findsNothing);
      expect(roundButton('Call Mr Nowak'), findsOneWidget);
      expect(find.text('LRK 204'), findsOneWidget);
    });

    testWidgets('the map goes from the whole route to the bus and back', (
      tester,
    ) async {
      final school = demoSchool();
      school.transport.start('north', TripRun.afternoon);
      await _show(tester, school, Feature.bus, Cast.anita);
      await tester.tap(roundButton('Follow the bus'));
      await settle(tester);
      await tester.tap(roundButton('Show the whole route'));
      await settle(tester);
      expect(roundButton('Follow the bus'), findsOneWidget);
    });

    testWidgets('a child without a bus', (tester) async {
      final school = demoSchool();
      final walker = school.directory.students.firstWhere(
        (s) => s.routeId == null,
      );
      await _show(tester, school, Feature.bus, walker.id);
      expect(find.text('You do not take the bus'), findsOneWidget);
      expect(roundButton('Call Ms Mbeki'), findsOneWidget);
      expect(find.text('14 seats free'), findsOneWidget);
      // Their parent is told about them by name.
      await _show(tester, school, Feature.bus, walker.guardianIds.first);
      school.session.pickChild(walker.id);
      await settle(tester, 600);
      expect(
        find.text('${walker.firstName} does not take the bus'),
        findsOneWidget,
      );
    });

    testWidgets('a bus nobody has started is not said to be coming', (
      tester,
    ) async {
      final (school, _) = tickingSchool(DateTime(2026, 3, 17, 15, 30));
      await _show(tester, school, Feature.bus, Cast.anita);
      expect(find.text('Was due at Lakeside at'), findsOneWidget);
      expect(find.text('The bus has not set off yet.'), findsOneWidget);
    });

    testWidgets('a rider the driver has not marked is not said to be on it', (
      tester,
    ) async {
      final (school, _) = tickingSchool(DateTime(2026, 3, 17, 14, 55));
      final t = school.transport..start('north', TripRun.afternoon);
      t.depart(t.trip('north', TripRun.afternoon));
      await _show(tester, school, Feature.bus, Cast.anita);
      expect(
        find.text('The driver has not marked Maya as on the bus'),
        findsOneWidget,
      );
    });

    testWidgets('at the weekend it gives Monday’s bus', (tester) async {
      final (school, _) = tickingSchool(DateTime(2026, 3, 21, 9));
      await _show(tester, school, Feature.bus, Cast.anita);
      expect(find.textContaining('at Lakeside'), findsWidgets);
      expect(find.bySemanticsLabel(RegExp('7:27 am')), findsWidgets);
      expect(find.text('No more buses today.'), findsOneWidget);
    });
  });

  group('the office', () {
    testWidgets('sees every bus, and opens one', (tester) async {
      final school = demoSchool();
      school.transport.start('east', TripRun.afternoon);
      await _show(tester, school, Feature.transport, Cast.cho);
      expect(find.text('1 bus on the road'), findsOneWidget);
      expect(find.text('0 of 16 on board'), findsOneWidget);
      expect(find.text('18 of 32 seats taken'), findsOneWidget);
      final tile = find.text('North loop');
      await tester.ensureVisible(tile);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(tile);
      await settle(tester);
      expect(find.text('Leaves Larkfield School at 2:52 pm'), findsOneWidget);
      expect(roundButton('Call Mr Nowak'), findsOneWidget);
      expect(
        find.text(
          'Not done yet. The driver checks the bus before '
          'setting off.',
          skipOffstage: false,
        ),
        findsOneWidget,
      );
    });

    testWidgets('opens a stop to see who uses it', (tester) async {
      final (school, _) = tickingSchool(DateTime(2026, 3, 17, 14, 55));
      final t = school.transport..start('north', TripRun.afternoon);
      t.tickOn(t.trip('north', TripRun.afternoon), Cast.maya);
      // It is three minutes behind, and has not left.
      await _show(tester, school, Feature.transport, Cast.mbeki, arg: 'north');
      final stop = find.text('Lakeside');
      await tester.ensureVisible(stop);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(stop);
      await settle(tester);
      expect(find.text('Afternoon run, 3:15 pm'), findsOneWidget);
      expect(find.text('On the bus'), findsOneWidget);
      await tester.tap(find.text('Maya Fernandes'));
      await settle(tester);
      expect(find.text('Afternoon run, 3:15 pm'), findsNothing);
      expect(find.text('Grade 8B'), findsWidgets);
    });

    testWidgets('deals with a call for help', (tester) async {
      final school = demoSchool();
      school.transport.start('north', TripRun.afternoon);
      school.transport.sos('north', Cast.nowak, 'At Larkfield School.');
      await _show(tester, school, Feature.transport, Cast.mbeki);
      expect(find.text('Help needed on the North loop'), findsOneWidget);
      expect(find.text('10:24 am. At Larkfield School.'), findsOneWidget);
      expect(find.text('Call Mr Nowak'), findsOneWidget);
      await tester.tap(find.text('Dealt with'));
      await settle(tester, 1000);
      expect(find.text('Help needed on the North loop'), findsNothing);
      await tester.tap(find.text('Undo'));
      await settle(tester, 1000);
      expect(find.text('Help needed on the North loop'), findsOneWidget);
      // Undone, it is there again for the principal as well.
      await _show(tester, school, Feature.transport, Cast.cho, arg: 'north');
      expect(find.text('Help needed on the North loop'), findsOneWidget);
    });
  });

  group('the store', () {
    test('remembers when riders got on and off', () {
      final (school, advance) = tickingSchool(DateTime(2026, 3, 17, 14, 52));
      final t = school.transport..start('north', TripRun.afternoon);
      Trip now() => t.trip('north', TripRun.afternoon);
      t.tickOn(now(), Cast.maya);
      expect(now().boarded, {Cast.maya});
      expect(t.gotOnAt(now(), Cast.maya), DateTime(2026, 3, 17, 14, 52));
      expect(t.gotOffAt(now(), Cast.maya), isNull);
      advance(const Duration(minutes: 20));
      t.tickOff(now(), Cast.maya);
      expect(t.gotOffAt(now(), Cast.maya), DateTime(2026, 3, 17, 15, 12));
      // Taking a tick back takes its time back too.
      t.tickOn(now(), Cast.maya);
      expect(now().boarded, isEmpty);
      expect(t.gotOnAt(now(), Cast.maya), isNull);
      // Without a note of the time there is none to give.
      t.toggleBoarded(now(), Cast.leo);
      expect(t.gotOnAt(now(), Cast.leo), isNull);
    });

    test('keeps those times, and reads data saved without them', () {
      final (school, _) = tickingSchool(DateTime(2026, 3, 17, 14, 52));
      final t = school.transport..start('north', TripRun.afternoon);
      Trip now(TransportStore of) => of.trip('north', TripRun.afternoon);
      t.tickOn(now(t), Cast.maya);
      final saved = jsonDecode(jsonEncode(t.toJson())) as Map<String, dynamic>;

      final (other, _) = tickingSchool(DateTime(2026, 3, 17, 14, 52));
      other.transport.restore(saved);
      expect(
        other.transport.gotOnAt(now(other.transport), Cast.maya),
        DateTime(2026, 3, 17, 14, 52),
      );
      other.transport.restore({...saved}..remove('ticks'));
      expect(now(other.transport).boarded, {Cast.maya});
      expect(other.transport.gotOnAt(now(other.transport), Cast.maya), isNull);
    });

    test('in the morning everyone gets off when the run ends', () {
      final (school, advance) = tickingSchool(DateTime(2026, 3, 17, 7));
      final t = school.transport..start('north', TripRun.morning);
      Trip now() => t.trip('north', TripRun.morning);
      t.tickOn(now(), Cast.maya);
      advance(const Duration(minutes: 40));
      t.finish(now());
      expect(t.gotOffAt(now(), Cast.maya), DateTime(2026, 3, 17, 7, 40));
      expect(t.gotOffAt(now(), Cast.leo), isNull);
    });

    test('leaving without riders marks them and tells their families', () {
      final (school, _) = tickingSchool(DateTime(2026, 3, 17, 7));
      final t = school.transport..start('north', TripRun.morning);
      Trip now() => t.trip('north', TripRun.morning);
      final before = school.inbox.forPerson(Cast.anita).length;
      t.leaveWithout(now(), const []);
      expect(school.inbox.forPerson(Cast.anita), hasLength(before));
      t.leaveWithout(now(), [Cast.leo, Cast.maya]);
      expect(now().skipped, {Cast.leo, Cast.maya});
      expect(school.inbox.forPerson(Cast.anita), hasLength(before + 2));
      expect(
        school.inbox.forPerson(Cast.anita).first.link,
        'bus:north/${Cast.maya}',
      );
    });

    test('a family can say the same thing only once', () {
      final school = demoSchool();
      final t = school.transport;
      Trip now() => t.trip('north', TripRun.afternoon);
      final before = school.inbox.forPerson(Cast.nowak).length;
      void say({required bool travelling}) => t.setTravelling(
        now(),
        Cast.maya,
        travelling: travelling,
        by: Cast.anita,
      );
      say(travelling: true);
      expect(school.inbox.forPerson(Cast.nowak), hasLength(before));
      say(travelling: false);
      say(travelling: false);
      expect(now().skipped, {Cast.maya});
      expect(school.inbox.forPerson(Cast.nowak), hasLength(before + 1));
      say(travelling: true);
      expect(now().skipped, isEmpty);
      // The driver hears how it stands, in place of what was said before.
      expect(school.inbox.forPerson(Cast.nowak), hasLength(before + 1));
    });
  });
}

/// Opens a page as somebody, over whatever was showing.
Future<void> _show(
  WidgetTester tester,
  School school,
  Feature feature,
  String personId, {
  String? arg,
}) async {
  school.session.signInAs(personId);
  useScreen(tester, Screens.phone);
  await pumpPage(
    tester,
    school,
    KeyedSubtree(key: UniqueKey(), child: transportPages[feature]!(arg)),
  );
  await settle(tester);
}
