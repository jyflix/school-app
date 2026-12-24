import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/teaching/register_page.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('register look', (tester) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool();
    s.leave.decide('leave-2', approve: true);
    await pumpPage(tester, s, const RegisterPage(), role: Role.teacher);
    await settle(tester);
    await shot(tester, 'reg-1-open');
    await tester.tap(find.text('Kofi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Nina'));
    await tester.pump();
    await tester.tap(find.text('Nina'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await shot(tester, 'reg-2-marked');
    await tester.tap(find.text('Everyone else is here'));
    await tester.pump();
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 150));
      await shot(tester, 'reg-wave-$i');
    }
    await settle(tester, 800);
    await shot(tester, 'reg-3-ticked');
    await tester.tap(find.text('Save register'));
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
      await shot(tester, 'reg-save-$i');
    }
    await settle(tester);
    await shot(tester, 'reg-4-saved');
    expect(tester.takeException(), isNull);
  });

  testWidgets('register dark and list', (tester) async {
    useScreen(tester, const Size(390, 1500));
    final s = demoSchool();
    s.leave.decide('leave-2', approve: true);
    await pumpPage(
      tester,
      s,
      const RegisterPage(),
      role: Role.teacher,
      brightness: Brightness.dark,
    );
    await settle(tester);
    await tester.tap(find.text('Kofi'));
    await tester.pump();
    await tester.tap(find.text('Nina'));
    await tester.pump();
    await tester.tap(find.text('Nina'));
    await settle(tester, 800);
    await shot(tester, 'reg-dark');
    await tester.tap(roundButton('Show as a list'));
    await settle(tester, 800);
    await shot(tester, 'reg-dark-list');
    expect(tester.takeException(), isNull);
  });
}
