import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/admin/admin.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  for (final b in Brightness.values) {
    testWidgets('today ${b.name}', (tester) async {
      useScreen(tester, const Size(390, 1500));
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        const AdminToday(),
        role: Role.admin,
        brightness: b,
      );
      await tester.pump(const Duration(milliseconds: 250));
      await shot(tester, 'td_${b.name}_a');
      await tester.pump(const Duration(milliseconds: 250));
      await shot(tester, 'td_${b.name}_b');
      await settle(tester);
      await shot(tester, 'td_${b.name}');
      final g = await tester.startGesture(const Offset(130, 158));
      for (var i = 0; i < 24; i++) {
        await g.moveBy(const Offset(8, 0));
        await tester.pump(const Duration(milliseconds: 30));
        if (i == 6) await shot(tester, 'td_${b.name}_s1');
        if (i == 15) await shot(tester, 'td_${b.name}_s2');
        if (i == 22) await shot(tester, 'td_${b.name}_s3');
      }
      await settle(tester, 500);
      await shot(tester, 'td_${b.name}_s4');
      await g.up();
      await settle(tester, 1500);
      expect(tester.takeException(), isNull);
    });

    testWidgets('insights ${b.name}', (tester) async {
      useScreen(tester, Screens.phone);
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        appPages.build(Feature.insights, null),
        role: Role.admin,
        brightness: b,
      );
      await tester.pump(const Duration(milliseconds: 300));
      await shot(tester, 'in_${b.name}_a');
      await settle(tester, 3000);
      await shot(tester, 'in_${b.name}_0');
      final asks = [
        'Which classes are struggling?',
        'Are results improving?',
        'Are fees coming in?',
        'How busy are teachers?',
      ];
      for (final (i, ask) in asks.indexed) {
        await tester.ensureVisible(find.text(ask));
        await tester.pump();
        await tester.tap(find.text(ask));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        if (i == 0) await shot(tester, 'in_${b.name}_mid');
        await settle(tester, 2000);
        await shot(tester, 'in_${b.name}_${i + 1}');
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('class sheet', (tester) async {
    useScreen(tester, Screens.phone);
    final school = demoSchool();
    await pumpPage(
      tester,
      school,
      appPages.build(Feature.insights, null),
      role: Role.admin,
    );
    await settle(tester);
    await tester.tap(find.text('Which classes are struggling?'));
    await settle(tester);
    await tester.tap(find.textContaining('5B, weakest'));
    await settle(tester);
    await shot(tester, 'in_sheet');
    expect(tester.takeException(), isNull);
  });
}
