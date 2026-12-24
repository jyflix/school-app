import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);
  testWidgets('race', (tester) async {
    for (final b in Brightness.values) {
      useScreen(tester, const Size(390, 1300));
      await pumpPage(
        tester,
        demoSchool(),
        appPages.build(Feature.houses),
        role: b == Brightness.light ? Role.student : Role.parent,
        brightness: b,
      );
      for (var i = 0; i < 9; i++) {
        await tester.pump(const Duration(milliseconds: 450));
        await shot(tester, 'race-${b.name}-$i');
      }
      await settle(tester, 1500);
      await shot(tester, 'race-${b.name}-end');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
