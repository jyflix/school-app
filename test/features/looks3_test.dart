import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/teaching/gradebook_page.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<void> press(WidgetTester tester, String key) async {
    await tester.tap(
      find.descendant(of: find.byType(Keypad), matching: find.text(key)),
    );
    await tester.pump();
  }

  for (final dark in [false, true]) {
    final b = dark ? Brightness.dark : Brightness.light;
    final tag = dark ? 'dark' : 'light';
    testWidgets('gradebook $tag', (tester) async {
      useScreen(tester, const Size(390, 1700));
      await pumpPage(
        tester,
        demoSchool(),
        const GradebookPage(),
        role: Role.teacher,
        brightness: b,
      );
      await settle(tester);
      await shot(tester, 'grade-$tag');
      expect(tester.takeException(), isNull);
    });
    testWidgets('typing $tag', (tester) async {
      useScreen(tester, Screens.phone);
      await pumpPage(
        tester,
        demoSchool(),
        const GradebookPage(),
        role: Role.teacher,
        brightness: b,
      );
      await settle(tester);
      await shot(tester, 'grade-type-0-$tag');
      await tester.tap(find.text('Enter the last 10'));
      await settle(tester, 700);
      await shot(tester, 'grade-type-1-$tag');
      await press(tester, '9');
      await tester.pump(const Duration(milliseconds: 100));
      await shot(tester, 'grade-type-2-$tag');
      await press(tester, '4');
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pump(const Duration(milliseconds: 60));
      await shot(tester, 'grade-type-3-$tag');
      await tester.pump(const Duration(milliseconds: 160));
      await shot(tester, 'grade-type-4-$tag');
      await settle(tester, 700);
      await press(tester, '1');
      await press(tester, '0');
      await press(tester, '5');
      await tester.pump(const Duration(milliseconds: 90));
      await shot(tester, 'grade-type-5-$tag');
      await settle(tester, 700);
      await shot(tester, 'grade-type-6-$tag');
      expect(tester.takeException(), isNull);
    });
  }
}
