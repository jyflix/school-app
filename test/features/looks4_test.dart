import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/teaching/merits_page.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  for (final dark in [false, true]) {
    final b = dark ? Brightness.dark : Brightness.light;
    final tag = dark ? 'dark' : 'light';
    testWidgets('merits $tag', (tester) async {
      useScreen(tester, Screens.phone);
      final s = demoSchool();
      await pumpPage(
        tester,
        s,
        const MeritsPage(),
        role: Role.teacher,
        brightness: b,
      );
      await settle(tester);
      await shot(tester, 'merit-0-$tag');
      await tester.tap(find.text('Maya'));
      await tester.tap(find.text('Lena'));
      await settle(tester, 900);
      await shot(tester, 'merit-1-$tag');
      await tester.tap(find.text('Outstanding effort'));
      await settle(tester, 700);
      await shot(tester, 'merit-2-$tag');
      await tester.tap(find.text('Give them 5 points each'));
      for (var i = 0; i < 10; i++) {
        for (var k = 0; k < 7; k++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        await shot(tester, 'merit-fly-$i-$tag');
      }
      await settle(tester, 1200);
      await shot(tester, 'merit-3-$tag');
      expect(tester.takeException(), isNull);
    });
  }
}
