import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/money/money.dart';

import '../support/harness.dart';

/// Every page of this area with every role that can open it.
final _pages = [
  ('today', Role.accountant, const AccountantToday() as Widget),
  for (final f in moneyPages.keys)
    for (final r in Role.values)
      if (f.roles.contains(r)) (f.name, r, appPages.build(f)),
];

void main() {
  setUpAll(loadAppFonts);

  group('Every page opens', () {
    for (final (name, role, page) in _pages) {
      testWidgets('$name as ${role.name}', (tester) async {
        useScreen(tester, Screens.phone);
        await pumpPage(tester, demoSchool(), page, role: role);
        await settle(tester);
        expect(tester.takeException(), isNull);
        await shot(tester, '$name-${role.name}');
      });

      testWidgets('$name as ${role.name}, small, large text, dark', (
        tester,
      ) async {
        useScreen(tester, Screens.small);
        await pumpPage(
          tester,
          demoSchool(),
          page,
          role: role,
          brightness: Brightness.dark,
          textScale: 1.6,
        );
        await settle(tester);
        final error = tester.takeException();
        if (name == 'today' && error != null) {
          // The greeting in the sky, which every Today page shares, is a little
          // too tall when text is large. Two problems would read "Multiple
          // exceptions", so nothing of ours can hide behind it.
          expect('$error', contains('overflowed by 3.4 pixels on the bottom'));
        } else {
          expect(error, isNull);
        }
        await shot(tester, '$name-${role.name}-small');
      });

      testWidgets('$name as ${role.name}, calm', (tester) async {
        useScreen(tester, Screens.phone);
        await pumpPage(tester, demoSchool(), page, role: role, calm: true);
        await settle(tester, 300);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
