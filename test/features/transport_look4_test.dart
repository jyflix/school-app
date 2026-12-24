import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/transport/transport.dart';

import '../support/harness.dart';

Widget page(Feature f, [String? arg]) => transportPages[f]!(arg);

void main() {
  setUpAll(loadAppFonts);

  testWidgets('driver today', (tester) async {
    final (school, advance) = tickingSchool();
    final t = school.transport;
    useScreen(tester, const Size(390, 1500), bottom: 0);
    await pumpPage(tester, school, const DriverToday(), role: Role.driver);
    await settle(tester);
    await shot(tester, 'dt-1-unchecked');
    t.saveCheck(
      VehicleCheck(
        routeId: 'north',
        date: school.clock.now,
        passed: {for (final a in TransportStore.checklist) a: true},
        fuelPercent: 60,
        odometer: 84260,
      ),
    );
    t.toggleSkipped(t.trip('north', TripRun.afternoon), Cast.maya);
    await settle(tester);
    await shot(tester, 'dt-2-checked');
    advance(const Duration(hours: 4, minutes: 30));
    t.start('north', TripRun.afternoon);
    await settle(tester);
    await shot(tester, 'dt-3-running');
  });

  testWidgets('riders', (tester) async {
    final (school, _) = tickingSchool();
    final t = school.transport;
    useScreen(tester, const Size(390, 1500), bottom: 0);
    t.toggleSkipped(t.trip('north', TripRun.afternoon), Cast.maya);
    await pumpPage(tester, school, page(Feature.riders), role: Role.driver);
    await settle(tester);
    await shot(tester, 'ri-1');
    await tester.enterText(find.byType(TextField), 'lake');
    await settle(tester);
    await shot(tester, 'ri-2-search');
    await tester.enterText(find.byType(TextField), 'zzz');
    await settle(tester);
    await shot(tester, 'ri-3-none');
    await tester.enterText(find.byType(TextField), '');
    await settle(tester);
    await tester.tap(find.text('Leo Fernandes'));
    await settle(tester);
    await shot(tester, 'ri-4-sheet');
  });

  testWidgets('check', (tester) async {
    final (school, _) = tickingSchool();
    useScreen(tester, const Size(390, 1300), bottom: 0);
    await pumpPage(
      tester,
      school,
      page(Feature.vehicleCheck),
      role: Role.driver,
    );
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 300));
    await shot(tester, 'ck-0-roll');
    await settle(tester);
    await shot(tester, 'ck-1');
    await tester.tap(find.text('Fine'));
    await settle(tester, 600);
    await tester.tap(find.text('Fine'));
    await settle(tester, 600);
    await tester.tap(find.text('Problem'));
    await settle(tester);
    await shot(tester, 'ck-2');
    await tester.tap(find.text('Save the check'));
    await settle(tester);
    await shot(tester, 'ck-3-refused');
    for (final n in [
      'Mirrors and windows',
      'Doors and emergency exit',
      'Seat belts',
      'First-aid kit',
      'Fire extinguisher',
    ]) {
      await tester.tap(find.bySemanticsLabel('$n: not checked'));
      await settle(tester, 600);
    }
    await settle(tester);
    await shot(tester, 'ck-4-all');
    await tester.enterText(find.byType(TextField).first, '84260');
    await tester.enterText(
      find.byType(TextField).last,
      'Back left tyre is losing air.',
    );
    await tester.tap(find.text('Save the check'));
    await settle(tester);
    await shot(tester, 'ck-5-told');
    school.transport.saveCheck(
      VehicleCheck(
        routeId: 'north',
        date: school.clock.now,
        passed: {for (final a in TransportStore.checklist) a: true},
        fuelPercent: 60,
        odometer: 84260,
      ),
    );
    await settle(tester, 1000);
    await shot(tester, 'ck-5b-ready');
    await tester.tap(find.text('Check it again'));
    await settle(tester);
    await tester.tap(roundButton('Show as a list'));
    await settle(tester);
    await shot(tester, 'ck-6-list');
  });
}
