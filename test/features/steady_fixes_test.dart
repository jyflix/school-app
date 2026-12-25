import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/feature.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/admin/findings.dart';

import '../support/harness.dart';
import '../support/page_steps.dart';

void main() {
  setUpAll(loadAppFonts);

  test('the Monday of a week, also at its end', () {
    for (final (day, monday) in [
      (16, 16),
      (17, 16),
      (20, 16),
      (21, 16),
      (22, 16),
      (23, 23),
    ]) {
      expect(mondayOf(DateTime(2026, 3, day, 15)), DateTime(2026, 3, monday));
    }
  });

  testWidgets('at the weekend the week that is ending still counts', (
    tester,
  ) async {
    final s = demoSchool(DateTime(2026, 3, 22, 10));
    final paid = [
      for (var i = 0; i < 7; i++)
        s.finance.collectedOn(DateTime(2026, 3, 16 + i)),
    ].fold(0, (a, b) => a + b);
    expect(paid, greaterThan(0));
    await openPage(
      tester,
      s,
      Feature.today,
      as: Cast.cho,
      size: const Size(390, 3000),
    );
    await settle(tester, 1500);
    expect(find.text('Nothing yet'), findsNothing);
    expect(
      find.text(
        tester.element(find.text('Fees paid this week')).fmt.money(paid),
      ),
      findsOneWidget,
    );
    final weeks = weeksInSchool(s.attendance);
    expect(
      attendanceFinding(weeks, s.clock.today).detail,
      contains('have been in this week'),
    );
  });

  testWidgets('enrolling someone with motion off', (tester) async {
    final s = demoSchool();
    final a = s.admissions.applicants.firstWhere(
      (a) => a.stage == AdmissionStage.offered,
    );
    await openPage(
      tester,
      s,
      Feature.admissions,
      as: Cast.cho,
      arg: a.id,
      calm: true,
    );
    await press(tester, button('Choose a class'));
    await press(
      tester,
      find.byWidgetPredicate(
        (w) => w is AppButton && w.label.startsWith('Enrol in'),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(button('Open their profile'), findsOneWidget);
  });

  testWidgets('week and day can change places back and forth quickly', (
    tester,
  ) async {
    final s = demoSchool();
    await openPage(
      tester,
      s,
      Feature.timetable,
      as: Cast.okafor,
      size: Screens.phone,
    );
    for (final view in ['Week', 'Day', 'Week', 'Day', 'Week', 'Day']) {
      await tester.tap(find.text(view));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.takeException(), isNull, reason: view);
    }
    await settle(tester, 900);
    expect(tester.takeException(), isNull);
  });
}
