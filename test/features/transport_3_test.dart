import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/transport/transport.dart';

import '../support/harness.dart';

/// A driver's day, done through the screen.
void main() {
  setUpAll(loadAppFonts);

  group('bus check', () {
    testWidgets(
      'refuses until it is complete, then tells the office of a fault',
      (tester) async {
        final school = demoSchool();
        final t = school.transport;
        await _show(tester, school, Feature.vehicleCheck, Cast.nowak);

        await tester.tap(find.text('Save the check'));
        await settle(tester, 800);
        expect(find.text('Look at everything first. 8 things to go.'), _once);
        expect(t.checkToday('north'), isNull);

        // One is a problem, and is taken back; the tyres really are one.
        await tester.tap(find.text('Problem'));
        await settle(tester, 600);
        expect(find.text('Marked as a problem'), _once);
        await tester.tap(find.text('Fine after all'));
        await settle(tester, 600);
        for (final item in TransportStore.checklist) {
          if (item == 'Lights and indicators') continue;
          final point = find.bySemanticsLabel('$item: not checked');
          await tester.tap(point);
          await settle(tester, 700);
          await tester.tap(find.text('Fine'));
          await settle(tester, 700);
          expect(find.bySemanticsLabel('$item: fine'), _once);
          if (item != 'Tyres and wheels') continue;
          // Tapping it again brings it back to be changed.
          await tester.tap(find.bySemanticsLabel('$item: fine'));
          await settle(tester, 700);
          await tester.tap(find.text('Problem'));
          await settle(tester, 700);
          expect(find.bySemanticsLabel('$item: problem'), _once);
        }
        await settle(tester, 600);

        await tester.tap(find.text('Save the check'));
        await settle(tester, 800);
        expect(find.text('Type the number on the dashboard.'), _once);
        expect(
          find.text('Say what is wrong, so the office can fix it.'),
          _once,
        );

        await tester.enterText(find.byType(TextField).first, '84100');
        await settle(tester, 300);
        expect(
          find.text('It was 84,212 last time, so it cannot be less.'),
          _once,
        );
        await tester.enterText(find.byType(TextField).first, '84260');
        await tester.enterText(
          find.byType(TextField).last,
          'Back left is soft.',
        );
        await tester.tap(find.text('Save the check'));
        await settle(tester);

        expect(find.text('The office has been told'), _once);
        final saved = t.checkToday('north')!;
        expect(saved.passed['Tyres and wheels'], isFalse);
        expect(saved.passed.values.where((ok) => !ok), hasLength(1));
        expect(saved.odometer, 84260);
        expect(saved.fuelPercent, 65);
        expect(saved.note, 'Back left is soft.');

        // The principal's message leads to the problem.
        final alert = school.inbox.forPerson(Cast.cho).first;
        expect(alert.link, 'transport:north');
        await _show(tester, school, Feature.transport, Cast.cho, arg: 'north');
        expect(
          find.textContaining(
            'Problem with tyres and wheels. Back left is soft',
          ),
          _once,
        );
      },
    );

    testWidgets('can be done as a list, and again', (tester) async {
      final school = demoSchool();
      await _show(tester, school, Feature.vehicleCheck, Cast.nowak);
      await tester.tap(roundButton('Show as a list'));
      await settle(tester, 600);
      for (var i = 0; i < 8; i++) {
        final fine = find.text('Fine').at(i);
        await tester.ensureVisible(fine);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(fine);
        await tester.pump(const Duration(milliseconds: 50));
      }
      final odometer = find.byType(TextField).first;
      await tester.ensureVisible(odometer);
      await tester.enterText(odometer, '84300');
      await tester.tap(find.text('Save the check'));
      await settle(tester);
      expect(find.text('Ready to drive'), _once);
      expect(school.transport.checkToday('north')!.allClear, isTrue);

      await tester.tap(find.text('Check it again'));
      await settle(tester, 800);
      expect(find.text('Ready to drive'), findsNothing);
      expect(find.text('Save the check'), _once);
    });
  });

  testWidgets('the next child comes into view by itself', (tester) async {
    final (school, _) = tickingSchool(DateTime(2026, 3, 17, 6, 58));
    await _show(tester, school, Feature.trip, Cast.nowak);
    await tester.tap(find.text('Start without checking'));
    await settle(tester);

    double bottomOf(String name) => tester.getRect(find.text(name)).bottom;
    final bar = tester.getRect(find.text('Leave Mill Lane')).top;
    expect(bottomOf('Tessa Ndlovu'), greaterThan(bar));
    for (final name in ['Hana Pham', 'Oscar Jimenez', 'Ravi Bakker']) {
      expect(bottomOf(name), lessThan(bar), reason: '$name is out of view');
      await tester.tap(find.text(name));
      await settle(tester, 1600);
    }
    expect(bottomOf('Tessa Ndlovu'), lessThan(bar));
    await tester.tap(find.text('Tessa Ndlovu'));
    await settle(tester, 1600);
    expect(find.text('Everyone is on'), _once);
  });

  testWidgets('a whole morning, with a parent following it', (tester) async {
    final (school, advance) = tickingSchool(DateTime(2026, 3, 17, 6, 58));
    final t = school.transport;
    Trip now() => t.trip('north', TripRun.morning);
    void drive([int seconds = 40]) => advance(Duration(seconds: seconds));

    // The bus has not been checked, so that comes first; it can be put off.
    await _show(tester, school, Feature.trip, Cast.nowak);
    expect(find.text('Morning run'), _once);
    expect(find.text('Check the bus'), _once);
    await tester.tap(find.text('Start without checking'));
    await settle(tester);
    expect(now().state, TripState.running);

    // Mill Lane.
    for (final name in ['Hana Pham', 'Oscar Jimenez', 'Ravi Bakker']) {
      await _tick(tester, name);
    }
    expect(find.text('3 of 4 on the bus'), _once);
    await _tick(tester, 'Tessa Ndlovu');
    await settle(tester);
    expect(find.text('Everyone is on'), _once);
    await tester.tap(find.text('Leave Mill Lane'));
    await settle(tester, 800);
    expect(now().moving, isTrue);

    // A parent looks.
    await _show(tester, school, Feature.bus, Cast.anita);
    expect(find.text('Comes to Lakeside in'), _once);
    expect(find.bySemanticsLabel(RegExp('^25 ?min|Lakeside in 25 min')), _some);
    expect(find.text('On the way to Orchard Road'), _once);
    expect(find.text('Maya is not on the bus yet'), _once);
    drive(20);
    school.clock.notifyListeners();
    await settle(tester, 1500);
    expect(find.bySemanticsLabel(RegExp('Lakeside in 21 min')), _some);

    // On to Lakeside, where Leo does not turn up.
    await _show(tester, school, Feature.trip, Cast.nowak);
    for (final stop in ['Orchard Road', 'Station Square']) {
      await tester.tap(find.text('Arrived at $stop'));
      await settle(tester, 800);
      for (final s in t.riders('north')) {
        if (s.stopId == t.currentStop(now()).id) t.tickOn(now(), s.id);
      }
      await settle(tester, 400);
      await tester.tap(find.text('Leave $stop'));
      await settle(tester, 800);
      drive();
    }
    await tester.tap(find.text('Arrived at Lakeside'));
    await settle(tester, 800);
    await _show(tester, school, Feature.bus, Cast.anita);
    expect(find.text('Here now'), _once);

    await _show(tester, school, Feature.trip, Cast.nowak);
    for (final name in [
      'Aiko Ramos',
      'Diego Kapoor',
      'Maya Fernandes',
      'Zainab Iyer',
    ]) {
      await _tick(tester, name);
    }
    await tester.tap(find.text('Leave Lakeside'));
    await settle(tester);
    expect(find.text('Leo is not on the bus'), _once);
    // Waiting changes nothing.
    await tester.tap(find.text('Wait at Lakeside'));
    await settle(tester);
    expect(now().moving, isFalse);
    expect(now().skipped, isEmpty);
    await tester.tap(find.text('Leave Lakeside'));
    await settle(tester);
    await tester.tap(find.text('Leave without Leo'));
    await settle(tester);
    expect(now().moving, isTrue);
    expect(now().skipped, {Cast.leo});
    expect(
      school.inbox.forPerson(Cast.anita).map((a) => a.title),
      contains('The bus left without Leo'),
    );

    // The parent sees when Maya got on, and that Leo did not.
    await _show(tester, school, Feature.bus, Cast.anita);
    final at = t.gotOnAt(now(), Cast.maya)!;
    expect(at.hour, 6);
    expect(find.textContaining('Maya got on at 6:5'), _once);
    expect(find.text('Reaches school in'), _once);
    await tester.tap(find.text('Leo'));
    await settle(tester);
    expect(find.text('Leo is not on this bus'), _once);

    // The rest of the way, and the last look down the bus.
    await _show(tester, school, Feature.trip, Cast.nowak);
    drive();
    await tester.tap(find.text('Arrived at Cedar Park'));
    await settle(tester, 800);
    for (final s in t.riders('north', stopId: 'n5')) {
      t.tickOn(now(), s.id);
    }
    await settle(tester, 400);
    await tester.tap(find.text('Leave Cedar Park'));
    await settle(tester, 800);
    drive();
    await tester.tap(find.text('Arrived at Larkfield School'));
    await settle(tester, 800);
    // The slider does nothing until the seats have been checked.
    await _slide(tester);
    expect(now().state, TripState.running);
    await tester.tap(find.text('I walked to the back and checked every seat'));
    await settle(tester);
    await _slide(tester);
    expect(now().state, TripState.finished);
    expect(now().dropped, hasLength(17));
    expect(find.text('Morning run finished'), _once);
    expect(find.text('Everyone is off the bus'), _once);
    expect(find.text('Did not travel'), _once);
    await tester.tap(find.text('Done'));
    await settle(tester);
    expect(find.text('Afternoon run'), _once);

    await _show(tester, school, Feature.bus, Cast.anita);
    await tester.tap(find.text('Maya'));
    await settle(tester);
    expect(find.text('Reaches Lakeside at'), _once);
    expect(find.textContaining('Reached school at'), _once);
  });

  testWidgets('the way home ends only when the bus is empty', (tester) async {
    final (school, _) = tickingSchool(DateTime(2026, 3, 17, 14, 50));
    final t = school.transport;
    Trip now() => t.trip('north', TripRun.afternoon);
    t.saveCheck(_fine(school));
    await _show(tester, school, Feature.trip, Cast.nowak);
    await tester.tap(find.text('Start the afternoon run'));
    await settle(tester);
    // A whole busload at once.
    await tester.tap(find.widgetWithText(AppButton, 'Everyone is on'));
    await settle(tester);
    // All but those who were not in school today.
    final aboard = now().boarded.length;
    expect(aboard, greaterThan(12));
    expect({
      ...now().boarded,
      for (final r in t.riders('north'))
        if (const {
          AttendanceMark.absent,
          AttendanceMark.excused,
        }.contains(school.attendance.markFor(r.id, school.clock.today)))
          r.id,
    }, hasLength(t.riders('north').length));
    await tester.tap(find.text('Leave Larkfield School'));
    await settle(tester, 800);
    while (!t.isLastStop(now())) {
      t.arrive(now());
      for (final s in t.riders('north')) {
        if (s.stopId == t.currentStop(now()).id) t.tickOff(now(), s.id);
      }
      t.depart(now());
    }
    await settle(tester, 600);
    await tester.tap(find.text('Arrived at Mill Lane'));
    await settle(tester);
    expect(
      find.textContaining('are still on the bus', skipOffstage: false),
      _once,
    );
    for (final r in t.riders('north')) {
      if (r.stopId != t.currentStop(now()).id) continue;
      if (now().boarded.contains(r.id)) await _tick(tester, r.name);
    }
    await settle(tester, 600);
    final seats = find.text('I walked to the back and checked every seat');
    await tester.scrollUntilVisible(
      seats,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(seats);
    await settle(tester);
    await _slide(tester);
    expect(now().state, TripState.finished);
    expect(find.text('$aboard'), _some);
  });

  testWidgets('running late reaches the families', (tester) async {
    final (school, _) = tickingSchool(DateTime(2026, 3, 17, 14, 50));
    final t = school.transport..start('north', TripRun.afternoon);
    Trip now() => t.trip('north', TripRun.afternoon);
    await _show(tester, school, Feature.trip, Cast.nowak);
    await tester.tap(find.text('Report a delay'));
    await settle(tester);
    // Both are needed before it can be sent.
    expect(find.text('Choose how late'), _once);
    await tester.tap(find.bySemanticsLabel('15 minutes'));
    await settle(tester, 400);
    await tester.tap(find.text('Choose a reason'));
    await settle(tester, 400);
    expect(now().delayMinutes, 0);
    await tester.tap(find.text('Roadworks'));
    await settle(tester, 400);
    await tester.tap(find.textContaining(RegExp(r'Tell \d+ families')));
    await settle(tester);
    expect(now().delayMinutes, 15);
    expect(find.text('15 min late: Roadworks'), _once);

    await _show(tester, school, Feature.bus, Cast.anita);
    expect(
      find.text('15 min late: Roadworks. Usually at Lakeside at 3:12 pm.'),
      _once,
    );
    expect(find.text('3:27 pm'), _once);

    // And it can be taken back.
    await _show(tester, school, Feature.trip, Cast.nowak);
    await tester.tap(find.text('Change'));
    await settle(tester);
    await tester.tap(find.text('Back on time'));
    await settle(tester);
    expect(now().delayMinutes, 0);
  });

  testWidgets('the emergency button needs the whole hold', (tester) async {
    final (school, _) = tickingSchool(DateTime(2026, 3, 17, 14, 50));
    final t = school.transport..start('north', TripRun.afternoon);
    List<AppAlert> calls(String id) => [
      for (final a in school.inbox.forPerson(id))
        if (a.kind == AlertKind.urgent && a.link == 'transport:north') a,
    ];
    await _show(tester, school, Feature.trip, Cast.nowak);
    final button = tester.getCenter(find.text('Emergency'));

    // Letting go early does nothing.
    var finger = await tester.startGesture(button);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.text('Keep holding'), _once);
    await finger.up();
    await settle(tester, 800);
    expect(calls(Cast.cho), isEmpty);
    expect(find.text('The office has been told'), findsNothing);

    // A tap asks first, and no means no.
    await tester.tapAt(button);
    await settle(tester);
    expect(find.text('Do you need help?'), _once);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(calls(Cast.cho), isEmpty);

    // The whole hold tells the office at once.
    finger = await tester.startGesture(button);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 1700));
    await tester.pump();
    expect(calls(Cast.cho), hasLength(1));
    expect(calls(Cast.mbeki), hasLength(1));
    await finger.up();
    await settle(tester);
    expect(find.text('The office has been told'), _once);
    await tester.tap(find.text('The bus has broken down'));
    await settle(tester, 600);
    expect(find.text('The office knows'), _once);
    expect(calls(Cast.cho), hasLength(2));
    await tester.tap(find.text('Back to the run'));
    await settle(tester);
    expect(find.textContaining('Office told'), _once);
    expect(t.trip('north', TripRun.afternoon).state, TripState.running);
  });

  testWidgets('riders can be found, and marked as not travelling', (
    tester,
  ) async {
    final school = demoSchool();
    final t = school.transport;
    Trip now() => t.trip('north', TripRun.afternoon);
    await _show(tester, school, Feature.riders, Cast.nowak);
    // In the order of the way home.
    expect(
      tester.getTopLeft(find.text('Cedar Park')).dy,
      lessThan(tester.getTopLeft(find.text('Lakeside')).dy),
    );
    await tester.enterText(find.byType(TextField), 'anita');
    await settle(tester, 600);
    expect(find.text('Maya Fernandes'), _once);
    expect(find.text('Leo Fernandes'), _once);
    expect(find.text('Hana Pham'), findsNothing);
    expect(roundButton('Call Anita Fernandes'), findsNWidgets(2));

    await tester.tap(find.text('Maya Fernandes'));
    await settle(tester);
    await tester.tap(find.text('Travelling this afternoon'));
    await settle(tester, 600);
    expect(now().skipped, {Cast.maya});
    Navigator.of(tester.element(find.text('Travelling this afternoon'))).pop();
    await settle(tester);
    expect(find.text('Not travelling'), _once);

    await tester.enterText(find.byType(TextField), 'nobody at all');
    await settle(tester, 600);
    expect(find.text('Nobody called “nobody at all”'), _once);

    // Today has it as well.
    await _show(tester, school, null, Cast.nowak);
    await tester.scrollUntilVisible(
      find.text('Lakeside, not travelling'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Lakeside, not travelling'), _once);
  });

  testWidgets('Today leads with the check, then starts the run', (
    tester,
  ) async {
    final (school, advance) = tickingSchool(DateTime(2026, 3, 17, 14, 40));
    await _show(tester, school, null, Cast.nowak, size: const Size(390, 1500));
    expect(find.text('Start the check'), _once);
    // Starting without a check asks first.
    await tester.tap(find.text('Start the afternoon run'));
    await settle(tester);
    expect(find.text('The bus has not been checked today'), _once);
    await tester.tap(find.text('Not yet'));
    await settle(tester);
    Trip now() => school.transport.trip('north', TripRun.afternoon);
    expect(now().state, TripState.waiting);

    school.transport.saveCheck(_fine(school));
    advance(const Duration(minutes: 10));
    await settle(tester);
    expect(find.text('Start the check'), findsNothing);
    expect(find.text('Bus checked'), _once);
    await tester.tap(find.text('Start the afternoon run'));
    await settle(tester);
    expect(now().state, TripState.running);
  });

  testWidgets('starting far too early asks first', (tester) async {
    final school = demoSchool();
    school.transport.saveCheck(_fine(school));
    await _show(tester, school, Feature.trip, Cast.nowak);
    await tester.tap(find.text('Start the afternoon run'));
    await settle(tester);
    expect(find.text('Start the afternoon run now?'), _once);
    await tester.tap(find.text('Start now'));
    await settle(tester);
    expect(
      school.transport.trip('north', TripRun.afternoon).state,
      TripState.running,
    );
  });
}

final _once = findsOneWidget;
final _some = findsWidgets;

/// Opens a page as somebody, over whatever was showing. A null feature is the
/// driver's Today.
Future<void> _show(
  WidgetTester tester,
  School school,
  Feature? feature,
  String personId, {
  String? arg,
  Size size = Screens.phone,
}) async {
  school.session.signInAs(personId);
  useScreen(tester, size);
  await pumpPage(
    tester,
    school,
    KeyedSubtree(
      key: UniqueKey(),
      child: feature == null
          ? const DriverToday()
          : transportPages[feature]!(arg),
    ),
  );
  await settle(tester);
}

Future<void> _tick(WidgetTester tester, String name) async {
  final row = find.text(name);
  await tester.ensureVisible(row);
  await tester.pump(const Duration(milliseconds: 50));
  await tester.tap(row);
  await settle(tester, 200);
}

Future<void> _slide(WidgetTester tester) async {
  await tester.drag(find.byType(SlideAction), const Offset(340, 0));
  await settle(tester);
}

VehicleCheck _fine(School school) => VehicleCheck(
  routeId: 'north',
  date: school.clock.now,
  passed: {for (final item in TransportStore.checklist) item: true},
  fuelPercent: 60,
  odometer: 84260,
);
