import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/transport/transport.dart';

import '../support/harness.dart';

Widget page(Feature f, [String? arg]) => transportPages[f]!(arg);

void busy(School school, void Function(Duration) advance) {
  final t = school.transport;
  Trip now(String r) => t.trip(r, TripRun.morning);
  t.saveCheck(
    VehicleCheck(
      routeId: 'north',
      date: school.clock.now,
      passed: {for (final a in TransportStore.checklist) a: true},
      fuelPercent: 60,
      odometer: 84260,
    ),
  );
  t.saveCheck(
    VehicleCheck(
      routeId: 'harbour',
      date: school.clock.now,
      passed: {for (final a in TransportStore.checklist) a: a != 'Seat belts'},
      fuelPercent: 60,
      odometer: 102950,
      note: 'Belt on seat 7 does not click.',
    ),
  );
  for (final (r, n) in [('north', 3), ('harbour', 1)]) {
    t.start(r, TripRun.morning);
    for (var i = 0; i < n; i++) {
      for (final s in t.riders(r, stopId: t.currentStop(now(r)).id)) {
        t.tickOn(now(r), s.id);
      }
      t.depart(now(r));
      if (i < n - 1) t.arrive(now(r));
    }
  }
  t.reportDelay(now('harbour'), 10, 'Traffic');
  advance(const Duration(seconds: 22));
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('office overview', (tester) async {
    final (school, advance) = tickingSchool(DateTime(2026, 3, 17, 7, 1));
    useScreen(tester, const Size(390, 1400), bottom: 0);
    await pumpPage(tester, school, page(Feature.transport), role: Role.admin);
    await settle(tester);
    await shot(tester, 'of-1-waiting');
    busy(school, advance);
    await settle(tester, 3000);
    await shot(tester, 'of-2-busy');
    school.transport.sos(
      'north',
      Cast.nowak,
      'On the way to Lakeside, with 9 children on board.',
    );
    school.transport.sos('north', Cast.nowak, 'The bus has broken down.');
    await settle(tester, 1000);
    await shot(tester, 'of-3-alarm');
  });

  testWidgets('office route', (tester) async {
    final (school, advance) = tickingSchool(DateTime(2026, 3, 17, 7, 1));
    busy(school, advance);
    useScreen(tester, const Size(390, 2150), bottom: 0);
    school.transport.sos(
      'north',
      Cast.nowak,
      'On the way to Lakeside, with 9 children on board.',
    );
    await pumpPage(
      tester,
      school,
      page(Feature.transport, 'north'),
      role: Role.admin,
    );
    await settle(tester, 3000);
    await shot(tester, 'or-1-north');
    await pumpPage(tester, school, Container(), role: Role.admin);
    await pumpPage(
      tester,
      school,
      page(Feature.transport, 'harbour'),
      role: Role.admin,
    );
    await settle(tester, 3000);
    await shot(tester, 'or-2-harbour');
    await tester.tap(find.text('Pier Road').last);
    await settle(tester);
    await shot(tester, 'or-3-sheet');
    await pumpPage(tester, school, Container(), role: Role.admin);
    await pumpPage(
      tester,
      school,
      page(Feature.transport, 'nowhere'),
      role: Role.admin,
    );
    await settle(tester, 1000);
    await shot(tester, 'or-4-none');
  });

  testWidgets('office tablet', (tester) async {
    final (school, advance) = tickingSchool(DateTime(2026, 3, 17, 7, 1));
    busy(school, advance);
    useScreen(tester, Screens.tablet);
    await pumpPage(
      tester,
      school,
      page(Feature.transport),
      role: Role.frontDesk,
      brightness: Brightness.dark,
    );
    await settle(tester, 3000);
    await shot(tester, 'of-tablet-dark');
  });
}
