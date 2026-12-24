import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/admin/admin.dart';
import 'package:school_app/features/desks/desks.dart';
import 'package:school_app/features/family/family.dart';
import 'package:school_app/features/transport/map/bus_map.dart';
import 'package:school_app/features/transport/map/map_names.dart';
import 'package:school_app/features/transport/transport.dart';

import '../support/harness.dart';

/// Things that once went wrong around the bus.
void main() {
  setUpAll(loadAppFonts);

  group('a call for help', () {
    testWidgets('leads Today for the office until one of them deals with it', (
      tester,
    ) async {
      final (school, advance) = tickingSchool(DateTime(2026, 3, 17, 14, 55));
      final t = school.transport..start('north', TripRun.afternoon);
      const help = 'Help needed on the North loop';
      await _show(tester, school, const FrontDeskToday(), Cast.mbeki);
      expect(find.text(help), findsNothing);
      t.sos('north', Cast.nowak, 'At Larkfield School.');
      t.sos('north', Cast.nowak, 'The bus has broken down.');
      await settle(tester, 800);
      expect(find.text(help), findsOneWidget);
      expect(tester.getTopLeft(find.text(help)).dy, lessThan(560));
      expect(find.textContaining('The bus has broken down.'), findsOneWidget);

      await _show(tester, school, const AdminToday(), Cast.cho);
      expect(find.text(help), findsOneWidget);

      // One of them deals with it. It is gone for both.
      advance(const Duration(minutes: 1));
      await _show(tester, school, const FrontDeskToday(), Cast.mbeki);
      await tester.tap(find.text('Dealt with'));
      await settle(tester, 1000);
      expect(find.text(help), findsNothing);
      await _show(tester, school, const AdminToday(), Cast.cho);
      expect(find.text(help), findsNothing);
      await _show(tester, school, _page(.transport), Cast.cho);
      expect(find.text(help), findsNothing);
      await _show(tester, school, _page(.transport, 'north'), Cast.cho);
      expect(find.textContaining('Ms Mbeki dealt with'), findsOneWidget);

      // The driver sees who has it.
      await _show(tester, school, _page(.trip), Cast.nowak);
      expect(find.text('Ms Mbeki has it'), findsOneWidget);
      expect(
        school.inbox.forPerson(Cast.nowak).first.title,
        'Ms Mbeki has your call for help',
      );
    });

    testWidgets('needs the whole hold with animations removed', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final (school, _) = tickingSchool(DateTime(2026, 3, 17, 14, 50));
      school.transport.start('north', TripRun.afternoon);
      int calls() => [
        for (final a in school.inbox.forPerson(Cast.cho))
          if (a.kind == AlertKind.urgent) a,
      ].length;
      await _show(tester, school, _page(.trip), Cast.nowak);
      final finger = await tester.startGesture(
        tester.getCenter(find.text('Emergency')),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(kLongPressTimeout);
      await tester.pump(const Duration(milliseconds: 100));
      expect(calls(), 0);
      await tester.pump(const Duration(milliseconds: 1200));
      await tester.pump();
      expect(calls(), 1);
      await finger.up();
      await settle(tester, 400);
    });
  });

  group('the bus check', () {
    testWidgets('never passes something nobody has looked at', (tester) async {
      final school = demoSchool();
      await _show(tester, school, _page(.vehicleCheck), Cast.nowak);
      await tester.tap(find.text('Problem'));
      await settle(tester, 600);
      // Another point only comes up to be looked at.
      await tester.tap(find.bySemanticsLabel('Brakes: not checked'));
      await settle(tester, 600);
      expect(find.bySemanticsLabel('Brakes: not checked'), findsOneWidget);
      expect(find.text('Brakes'), findsOneWidget);
      expect(find.text('Problem'), findsOneWidget);

      // The problem can be left behind.
      await tester.tap(find.bySemanticsLabel('Lights and indicators: problem'));
      await settle(tester, 600);
      expect(find.text('Marked as a problem'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await settle(tester, 600);
      expect(find.text('Brakes'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Lights and indicators: problem'),
        findsOneWidget,
      );
    });

    testWidgets('takes two quick taps as one answer', (tester) async {
      await _show(tester, demoSchool(), _page(.vehicleCheck), Cast.nowak);
      final fine = tester.getCenter(find.text('Fine'));
      await tester.tapAt(fine);
      await tester.pump(const Duration(milliseconds: 160));
      await tester.tapAt(fine);
      await settle(tester, 600);
      expect(find.bySemanticsLabel(RegExp(': fine')), findsOneWidget);
    });

    testWidgets('is not asked for once both runs are over', (tester) async {
      final (school, _) = tickingSchool(DateTime(2026, 3, 17, 15, 50));
      final t = school.transport..start('north', TripRun.afternoon);
      t.finish(t.trip('north', TripRun.afternoon));
      await _show(tester, school, const DriverToday(), Cast.nowak);
      expect(find.text('Start the check'), findsNothing);
      expect(find.text('The bus was not checked today'), findsOneWidget);
    });
  });

  testWidgets('two quick taps leave the stop, and do not arrive at the next', (
    tester,
  ) async {
    final (school, _) = tickingSchool(DateTime(2026, 3, 17, 7, 2));
    final t = school.transport..start('north', TripRun.morning);
    Trip now() => t.trip('north', TripRun.morning);
    for (final r in t.riders('north', stopId: 'n1')) {
      t.tickOn(now(), r.id);
    }
    await _show(tester, school, _page(.trip), Cast.nowak);
    final button = tester.getCenter(find.text('Leave Mill Lane'));
    await tester.tapAt(button);
    await tester.pump(const Duration(milliseconds: 160));
    await tester.tapAt(button);
    await tester.pump(const Duration(milliseconds: 160));
    expect(now().moving, isTrue);
    await settle(tester, 800);
    await tester.tapAt(button);
    await settle(tester, 800);
    expect(now().moving, isFalse);
  });

  testWidgets('the words about the position never cover the map', (
    tester,
  ) async {
    final school = demoSchool();
    Future<void> check(Widget page, String who, Finder shown) async {
      useScreen(tester, Screens.small);
      school.session.signInAs(who);
      await pumpPage(
        tester,
        school,
        KeyedSubtree(key: UniqueKey(), child: page),
        textScale: 1.6,
      );
      await settle(tester);
      final words = tester.getRect(find.byType(Simulated));
      final map = tester.getRect(shown.first);
      expect(words.overlaps(map), isFalse);
    }

    await check(
      _page(.bus),
      Cast.anita,
      find.descendant(
        of: find.byType(BusMap),
        matching: find.byType(ClipRRect),
      ),
    );
    // The picture behind this one is larger than what shows of it.
    await check(
      _page(.trip),
      Cast.nowak,
      find.descendant(
        of: find.byType(SliverPersistentHeader),
        matching: find.byType(ClipRect),
      ),
    );
  });

  testWidgets('riders do not come in again each time they are scrolled to', (
    tester,
  ) async {
    final school = demoSchool();
    await _show(tester, school, _page(.riders), Cast.nowak);
    final list = find.byType(CustomScrollView);
    Iterable<Opacity> rows() => tester.widgetList(
      find.descendant(
        of: find.byType(SliverList),
        matching: find.byType(Opacity),
      ),
    );
    await tester.drag(list, const Offset(0, -900));
    await tester.pump();
    for (final o in rows()) {
      expect(o.opacity, 1);
    }
    await tester.drag(list, const Offset(0, 900));
    await tester.pump();
    for (final o in rows()) {
      expect(o.opacity, 1);
    }
  });

  group('a family', () {
    testWidgets('is not told of a bus their child is not on', (tester) async {
      final (school, _) = tickingSchool(DateTime(2026, 3, 17, 13));
      final trip = school.transport.trip('north', TripRun.afternoon);
      await _today(tester, school);
      expect(find.text('North loop bus'), findsOneWidget);
      expect(find.text('3:12'), findsOneWidget);
      school.transport.setTravelling(
        trip,
        Cast.maya,
        travelling: false,
        by: Cast.anita,
      );
      await settle(tester, 600);
      expect(find.text('North loop bus'), findsNothing);
      expect(find.text('Not taking the bus'), findsOneWidget);
      expect(find.text('3:12'), findsNothing);
      expect(
        find.textContaining('${_bell(TimetableStore.dayEnd)} pm'),
        findsWidgets,
      );
    });

    testWidgets('sees a child sent home as off the bus, and so does the '
        'driver', (tester) async {
      final (school, _) = tickingSchool(DateTime(2026, 3, 17, 13));
      school.frontDesk.logHealthVisit(
        studentId: Cast.maya,
        complaint: 'Fever',
        care: 'Rested.',
        outcome: CareOutcome.sentHome,
      );
      await _show(tester, school, _page(.bus), Cast.anita);
      expect(find.text('Maya is not on this bus'), findsOneWidget);
      expect(find.text('Sent home.'), findsOneWidget);
      expect(find.text('Maya takes the bus this afternoon'), findsNothing);
      await _show(tester, school, _page(.riders), Cast.nowak);
      await tester.enterText(find.byType(TextField), 'maya');
      await settle(tester, 600);
      expect(find.text('Sent home'), findsOneWidget);
    });

    testWidgets('finds one time for the bus on every page', (tester) async {
      final (school, _) = tickingSchool(DateTime(2026, 3, 17, 6, 58));
      final t = school.transport..start('north', TripRun.morning);
      Trip now() => t.trip('north', TripRun.morning);
      t
        ..depart(now())
        ..reportDelay(now(), 15, 'Roadworks');
      await _show(tester, school, _page(.bus), Cast.anita);
      expect(find.bySemanticsLabel(RegExp('Lakeside in 40 min')), findsWidgets);
      expect(find.text('7:38 am', skipOffstage: false), findsOneWidget);
      await _today(tester, school);
      expect(find.text('7:38'), findsOneWidget);
      await _show(tester, school, _page(.trip), Cast.nowak);
      expect(find.text('Due 7:21 am'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^23 ?min')), findsWidgets);
    });

    testWidgets('is not told a bus will leave at a time already past', (
      tester,
    ) async {
      final (school, advance) = tickingSchool(DateTime(2026, 3, 17, 15));
      await _show(tester, school, _page(.bus), Cast.anita);
      expect(find.textContaining('In 12 min'), findsNothing);
      expect(
        find.textContaining('due to leave Larkfield School at 2:52 pm'),
        findsWidgets,
      );
      await _show(tester, school, _page(.bus), Cast.maya);
      expect(find.textContaining('Be at the bus'), findsNothing);
      // Long after, it is about tomorrow.
      advance(const Duration(hours: 5, minutes: 30));
      await _show(tester, school, _page(.bus), Cast.anita);
      expect(find.text('Was due at Lakeside at'), findsNothing);
      expect(find.text('Tomorrow at Lakeside'), findsOneWidget);
    });

    testWidgets('sees one time of arrival for two children on one bus', (
      tester,
    ) async {
      final school = demoSchool();
      for (final child in [Cast.maya, Cast.leo]) {
        await _today(tester, school, child: child);
        expect(find.text('7:47'), findsOneWidget, reason: child);
      }
    });

    testWidgets('sees when a child who came late came in', (tester) async {
      // Nobody had driven the bus yet when the day began.
      final (school, advance) = tickingSchool(DateTime(2026, 3, 17, 7));
      advance(const Duration(hours: 2, minutes: 12));
      school.frontDesk.logLate(Cast.leo, 'Overslept');
      await _today(tester, school, child: Cast.leo);
      expect(find.text('9:12'), findsOneWidget);
    });

    testWidgets('is reminded of a club that meets while the bus leaves', (
      tester,
    ) async {
      // Leo has football on a Friday.
      final (school, _) = tickingSchool(DateTime(2026, 3, 20, 13));
      await _today(tester, school, child: Cast.leo, height: 3000);
      expect(find.textContaining('unless Leo stays for'), findsOneWidget);
    });

    testWidgets('sees notices for the child they have picked', (tester) async {
      final school = demoSchool();
      const goggles = 'Bring your goggles';
      await _today(tester, school, child: Cast.maya, height: 3000);
      expect(find.textContaining(goggles), findsWidgets);
      await _today(tester, school, child: Cast.leo, height: 3000);
      expect(find.text('From the school'), findsOneWidget);
      expect(find.textContaining(goggles), findsNothing);
    });
  });
}

String _bell(int minute) =>
    '${(minute ~/ 60 - 1) % 12 + 1}:${'${minute % 60}'.padLeft(2, '0')}';

Widget _page(Feature feature, [String? arg]) => transportPages[feature]!(arg);

Future<void> _today(
  WidgetTester tester,
  School school, {
  String child = Cast.maya,
  double height = 1900,
}) async {
  school.session
    ..signInAs(Cast.anita)
    ..pickChild(child);
  await _show(
    tester,
    school,
    const ParentToday(),
    null,
    size: Size(390, height),
  );
}

/// Opens a page as somebody, over whatever was showing. Without a person it
/// stays with whoever is signed in.
Future<void> _show(
  WidgetTester tester,
  School school,
  Widget page,
  String? personId, {
  Size size = Screens.phone,
}) async {
  if (personId != null) school.session.signInAs(personId);
  useScreen(tester, size);
  await pumpPage(tester, school, KeyedSubtree(key: UniqueKey(), child: page));
  await settle(tester);
}
