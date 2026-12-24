import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/transport/transport.dart';

import '../support/harness.dart';

Widget page(Feature f, [String? arg]) => transportPages[f]!(arg);

void main() {
  setUpAll(loadAppFonts);

  testWidgets('family', (tester) async {
    final (school, advance) = tickingSchool(DateTime(2026, 3, 17, 6, 50));
    final t = school.transport;
    Trip now([TripRun run = TripRun.morning]) => t.trip('north', run);
    useScreen(tester, const Size(390, 1560), bottom: 0);
    await pumpPage(
      tester,
      school,
      page(Feature.bus, 'north'),
      role: Role.parent,
    );
    await settle(tester);
    await shot(tester, 'fa-1-before');
    advance(const Duration(minutes: 12));
    t.start('north', TripRun.morning);
    t.depart(now());
    advance(const Duration(seconds: 20));
    t.reportDelay(now(), 5, 'Roadworks');
    await settle(tester, 3000);
    await shot(tester, 'fa-2-coming');
    for (var i = 0; i < 2; i++) {
      t.arrive(now());
      t.depart(now());
      advance(const Duration(seconds: 40));
    }
    t.arrive(now());
    await settle(tester, 3000);
    await shot(tester, 'fa-3-here');
    t.tickOn(now(), Cast.maya);
    t.depart(now());
    advance(const Duration(seconds: 14));
    await tester.tap(roundButton('Follow the bus'));
    await settle(tester, 3000);
    await shot(tester, 'fa-4-riding');
    t.arrive(now());
    t.depart(now());
    advance(const Duration(seconds: 40));
    t.arrive(now());
    await settle(tester, 3000);
    await shot(tester, 'fa-5-school');
    t.finish(now());
    advance(const Duration(hours: 7, minutes: 50));
    await settle(tester);
    await shot(tester, 'fa-6-pm');
    t.start('north', TripRun.afternoon);
    t.tickOn(now(TripRun.afternoon), Cast.maya);
    t.depart(now(TripRun.afternoon));
    advance(const Duration(seconds: 20));
    await settle(tester, 3000);
    await shot(tester, 'fa-7-home');
    t.arrive(now(TripRun.afternoon));
    t.depart(now(TripRun.afternoon));
    advance(const Duration(seconds: 40));
    t.arrive(now(TripRun.afternoon));
    t.tickOff(now(TripRun.afternoon), Cast.maya);
    t.depart(now(TripRun.afternoon));
    advance(const Duration(seconds: 20));
    await settle(tester, 3000);
    await shot(tester, 'fa-8-passed');
    for (var i = 0; i < 3; i++) {
      t.arrive(now(TripRun.afternoon));
      t.depart(now(TripRun.afternoon));
    }
    t.arrive(now(TripRun.afternoon));
    t.finish(now(TripRun.afternoon));
    await settle(tester, 3000);
    await shot(tester, 'fa-9-over');
  });

  testWidgets('no bus', (tester) async {
    final school = demoSchool();
    useScreen(tester, const Size(390, 1300), bottom: 0);
    school.session.signInAs(
      school.directory.students.firstWhere((s) => s.routeId == null).id,
    );
    await pumpPage(tester, school, page(Feature.bus), role: Role.student);
    await settle(tester);
    await shot(tester, 'fa-none');
  });
  testWidgets('student', (tester) async {
    final school = demoSchool();
    useScreen(tester, const Size(390, 1300), bottom: 0);
    await pumpPage(
      tester,
      school,
      page(Feature.bus),
      role: Role.student,
      brightness: Brightness.dark,
    );
    await settle(tester);
    await shot(tester, 'fa-student-dark');
  });
}
