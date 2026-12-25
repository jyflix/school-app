import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/shell.dart';
import 'package:school_app/app/sun_bar.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/family/family.dart';
import 'package:school_app/features/transport/transport.dart';
import 'package:school_app/features/transport/trip/big_action.dart';

import '../support/clock.dart';
import '../support/harness.dart';

/// Putting right who is on the bus, and what the family then reads.
void main() {
  setUpAll(loadAppFonts);

  group('the Trip tab', () {
    testWidgets('leaves yesterday behind when a new run starts', (
      tester,
    ) async {
      final (school, advance) = tickingSchool(DateTime(2026, 3, 17, 15, 40));
      final t = school.transport..start('north', TripRun.afternoon);
      _toLastStop(t, TripRun.afternoon);
      await _show(tester, school, Feature.trip, Cast.nowak);
      await _finish(tester);
      expect(find.text('Afternoon run finished'), findsOneWidget);

      // The app stays open overnight.
      advance(const Duration(hours: 15, minutes: 20));
      t.start('north', TripRun.morning);
      await settle(tester);
      expect(find.text('Leave Mill Lane'), findsOneWidget);
      expect(find.text('Afternoon run'), findsNothing);
    });

    testWidgets('shows the afternoon run once it is on, done or not', (
      tester,
    ) async {
      final (school, advance) = tickingSchool(DateTime(2026, 3, 17, 7, 2));
      final t = school.transport..start('north', TripRun.morning);
      _toLastStop(t, TripRun.morning);
      await _show(tester, school, Feature.trip, Cast.nowak);
      await _finish(tester);
      expect(find.text('Done'), findsOneWidget);

      advance(const Duration(hours: 7));
      t.start('north', TripRun.afternoon);
      await settle(tester);
      expect(find.text('Morning run finished'), findsNothing);
      expect(find.text('Leave Larkfield School'), findsOneWidget);
    });
  });

  group('a child ticked on by mistake', () {
    testWidgets('comes off the bus in two taps, and the run can end', (
      tester,
    ) async {
      final (school, advance) = tickingSchool(DateTime(2026, 3, 17, 14, 52));
      final t = school.transport..start('north', TripRun.afternoon);
      Trip now() => t.trip('north', TripRun.afternoon);
      t.tickOn(now(), Cast.leo);
      school.inbox.markAllRead(Cast.anita);
      t.depart(now());
      advance(const Duration(minutes: 5));
      await _show(tester, school, Feature.trip, Cast.nowak);
      await tester.tap(find.bySemanticsLabel(RegExp('1 child on the bus')));
      await settle(tester);
      await tester.tap(find.text('Not here'));
      await settle(tester);
      expect(now().boarded, isEmpty);
      final news = [
        for (final a in school.inbox.forPerson(Cast.anita))
          if (a.title.contains('Leo') && a.kind == AlertKind.bus) a,
      ];
      expect([for (final a in news) a.title], ['The bus left without Leo']);
      expect(
        news.single.body,
        'It left school at 2:52. '
        'The driver had marked Leo as on the bus by mistake.',
      );

      // Nobody is left who would keep the run from ending.
      Navigator.of(tester.element(find.text('Who is on the bus'))).pop();
      await settle(tester);
      _toLastStop(t, TripRun.afternoon);
      await settle(tester);
      await _finish(tester);
      expect(now().state, TripState.finished);
    });

    testWidgets('comes off at their own stop with one', (tester) async {
      final (school, _) = tickingSchool(DateTime(2026, 3, 17, 14, 52));
      final t = school.transport..start('north', TripRun.afternoon);
      Trip now() => t.trip('north', TripRun.afternoon);
      t.tickOn(now(), Cast.leo);
      while (t.currentStop(now()).id != 'n4') {
        t
          ..depart(now())
          ..arrive(now());
      }
      await _show(tester, school, Feature.trip, Cast.nowak);
      await tester.tap(roundButton('Leo is not on the bus'));
      await settle(tester);
      expect(t.onBoard(now()), isEmpty);
      expect(_news(school, Cast.anita).first, 'The bus left without Leo');
      expect(find.text('Leo Fernandes'), findsNothing);

      // A slip of the finger is put right just as fast.
      await tester.tap(find.text('Undo'));
      await settle(tester);
      expect([for (final s in t.onBoard(now())) s.id], [Cast.leo]);
      expect(_news(school, Cast.anita).first, 'Leo is on the bus');
      expect(t.gotOnAt(now(), Cast.leo), DateTime(2026, 3, 17, 14, 52));
    });

    testWidgets('can be put right from Riders as well', (tester) async {
      final (school, _) = tickingSchool(DateTime(2026, 3, 17, 14, 52));
      final t = school.transport..start('north', TripRun.afternoon);
      Trip now() => t.trip('north', TripRun.afternoon);
      t.tickOn(now(), Cast.leo);
      t.depart(now());
      await _show(tester, school, Feature.riders, Cast.nowak);
      await tester.enterText(find.byType(TextField), 'leo f');
      await settle(tester, 600);
      await tester.tap(find.text('Leo Fernandes'));
      await settle(tester);
      await tester.tap(find.text('Leo is not on the bus'));
      await settle(tester);
      expect(now().boarded, isEmpty);
      expect(_news(school, Cast.anita).first, 'The bus left without Leo');
    });
  });

  group('a child who missed their stop', () {
    testWidgets('can get on at the next, and the family reads where', (
      tester,
    ) async {
      final (school, advance) = tickingSchool(DateTime(2026, 3, 17, 7, 2));
      final t = school.transport..start('north', TripRun.morning);
      Trip now() => t.trip('north', TripRun.morning);
      _driveTo(t, advance, TripRun.morning, 'n4');
      t
        ..leaveWithout(now(), [Cast.leo])
        ..depart(now());
      advance(const Duration(minutes: 8));
      t.arrive(now());
      await _show(tester, school, Feature.trip, Cast.nowak);
      expect(find.text('Leo Fernandes'), findsNothing);
      final other = find.text('Someone else got on here');
      await tester.ensureVisible(other);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(other);
      await settle(tester);
      await tester.tap(find.text('Leo Fernandes'));
      await settle(tester);
      expect(now().boarded, {Cast.leo});
      // The driver sees it where they are looking.
      expect(find.text('Leo Fernandes'), findsOneWidget);
      final news = school.inbox.forPerson(Cast.anita).first;
      expect(news.title, 'Leo is on the bus');
      expect(news.body, 'Picked up at Cedar Park.');

      school.session.signInAs(Cast.anita);
      school.session.pickChild(Cast.leo);
      await _show(tester, school, Feature.bus, null);
      expect(find.text('Leo got on at 7:34 am'), findsOneWidget);
      expect(find.text('At Cedar Park. Now on the bus.'), findsOneWidget);
    });

    testWidgets('is left behind in so many words, during the run and after', (
      tester,
    ) async {
      final (school, advance) = tickingSchool(DateTime(2026, 3, 17, 7, 2));
      final t = school.transport..start('north', TripRun.morning);
      Trip now() => t.trip('north', TripRun.morning);
      _driveTo(t, advance, TripRun.morning, 'n4');
      t
        ..leaveWithout(now(), [Cast.leo])
        ..depart(now());
      advance(const Duration(minutes: 4));
      school.session.signInAs(Cast.anita);
      school.session.pickChild(Cast.leo);
      await _show(tester, school, Feature.bus, null);
      expect(find.text('The bus left without Leo'), findsOneWidget);
      expect(find.text('Leo was not at Lakeside at 7:26 am.'), findsOneWidget);
      expect(find.textContaining('Not travelling'), findsNothing);

      _toLastStop(t, TripRun.morning);
      t.finish(now());
      await settle(tester);
      expect(
        find.text('The bus left without Leo at 7:26 am this morning.'),
        findsOneWidget,
      );
    });
  });

  group('a phone left open overnight', () {
    for (final page in [
      Feature.today,
      Feature.trip,
      Feature.riders,
      Feature.vehicleCheck,
    ]) {
      testWidgets('shows the driver the new day, ${page.name}', (tester) async {
        await expectToFollowTheClock(
          tester,
          tickingSchool(DateTime(2026, 3, 17, 15, 50)),
          page,
          who: Cast.nowak,
          until: DateTime(2026, 3, 18, 6, 50),
        );
      });
    }

    testWidgets('does not take yesterday\'s walk round the bus for today\'s', (
      tester,
    ) async {
      final (school, advance) = tickingSchool(DateTime(2026, 3, 17, 6, 40));
      await _show(tester, school, Feature.vehicleCheck, Cast.nowak);
      await tester.tap(roundButton('Show as a list'));
      await settle(tester, 600);
      for (final fine in find.text('Fine').evaluate().toList()) {
        await tester.ensureVisible(find.byWidget(fine.widget));
        await tester.tap(find.byWidget(fine.widget));
        await settle(tester, 300);
      }
      await tester.enterText(find.byType(EditableText).first, '84300');
      await tester.tap(find.text('Save the check'));
      await settle(tester);
      expect(school.transport.checkToday('north'), isNotNull);

      advance(const Duration(days: 1));
      school.clock.wake();
      await settle(tester);
      await tester.tap(find.text('Save the check'));
      await settle(tester);
      expect(school.transport.checkToday('north'), isNull);
      expect(find.textContaining('8 things to go'), findsOneWidget);
      expect(find.text('84300'), findsNothing);
    });
  });

  testWidgets('a driver sees the whole button for the check at once', (
    tester,
  ) async {
    final (school, _) = tickingSchool(DateTime(2026, 3, 17, 6, 40));
    useScreen(tester, Screens.phone);
    await pumpPage(tester, school, const RoleShell(), role: Role.driver);
    await settle(tester);
    final button = tester.getRect(
      find.ancestor(
        of: find.text('Start the check'),
        matching: find.byType(BigAction),
      ),
    );
    expect(
      button.bottom,
      lessThanOrEqualTo(tester.getRect(find.byType(SunBar)).top),
    );
  });

  testWidgets('a child who got off elsewhere is said to be there', (
    tester,
  ) async {
    final (school, advance) = tickingSchool(DateTime(2026, 3, 17, 14, 52));
    final t = school.transport..start('north', TripRun.afternoon);
    Trip now() => t.trip('north', TripRun.afternoon);
    t.tickOn(now(), Cast.leo);
    _driveTo(t, advance, TripRun.afternoon, 'n1');
    t.tickOff(now(), Cast.leo);
    expect(_news(school, Cast.anita).first, 'Leo got off the bus');
    school.session.signInAs(Cast.anita);
    school.session.pickChild(Cast.leo);
    await _show(tester, school, Feature.bus, null);
    expect(find.textContaining(RegExp('Leo got off at .*Mill Lane')), _once);
    await _showPage(tester, school, const ParentToday());
    expect(find.textContaining('Lakeside'), findsNothing);
    expect(find.textContaining('Got off at Mill Lane'), findsWidgets);
  });
}

final _once = findsOneWidget;

List<String> _news(School school, String id) => [
  for (final a in school.inbox.forPerson(id))
    if (a.kind == AlertKind.bus) a.title,
];

/// Drives on, four minutes at a time, until the bus stands at a stop.
void _driveTo(
  TransportStore t,
  void Function(Duration) advance,
  TripRun run,
  String stopId,
) {
  Trip now() => t.trip('north', run);
  while (t.currentStop(now()).id != stopId) {
    t.depart(now());
    advance(const Duration(minutes: 8));
    t.arrive(now());
  }
}

void _toLastStop(TransportStore t, TripRun run) {
  Trip now() => t.trip('north', run);
  if (now().moving) t.arrive(now());
  while (!t.isLastStop(now())) {
    t
      ..depart(now())
      ..arrive(now());
  }
}

/// Checks the seats and slides to end the run.
Future<void> _finish(WidgetTester tester) async {
  final seats = find.text('I walked to the back and checked every seat');
  await tester.ensureVisible(seats);
  await tester.pump(const Duration(milliseconds: 100));
  await tester.tap(seats);
  await settle(tester);
  final slider = tester.getRect(find.byType(SlideAction));
  await tester.dragFrom(
    Offset(slider.left + 30, slider.center.dy),
    Offset(slider.width, 0),
  );
  await settle(tester, 2500);
}

Future<void> _show(
  WidgetTester tester,
  School school,
  Feature feature,
  String? personId,
) => _showPage(tester, school, transportPages[feature]!(null), personId);

/// Opens a page as somebody, over whatever was showing. Without a person it
/// stays with whoever is signed in.
Future<void> _showPage(
  WidgetTester tester,
  School school,
  Widget page, [
  String? personId,
]) async {
  if (personId != null) school.session.signInAs(personId);
  useScreen(tester, const Size(390, 1400));
  await pumpPage(tester, school, KeyedSubtree(key: UniqueKey(), child: page));
  await settle(tester);
}
