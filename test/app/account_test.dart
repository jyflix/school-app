import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/app.dart';
import 'package:school_app/app/sun_bar.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('student today, top to bottom', (tester) async {
    useScreen(tester, const Size(390, 1900));
    final s = demoSchool()..session.signInAs(Cast.demoFor[Role.student]!);
    s.session.learnSun();
    await tester.pumpWidget(SundialApp(school: s));
    await settle(tester);
    await shot(tester, 'student-long');
    await tester.ensureVisible(find.text('Sunny'));
    await tester.pump();
    await tester.tap(find.text('Rainy'));
    await settle(tester, 800);
    await shot(tester, 'student-mood');
    expect(tester.takeException(), isNull);
  });

  testWidgets('account pages', (tester) async {
    useScreen(tester, const Size(390, 1500));
    final s = demoSchool()..session.signInAs(Cast.demoFor[Role.student]!);
    await tester.pumpWidget(SundialApp(school: s));
    await settle(tester, 1600);
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    Future<void> visit(String name) async {
      await settle(tester, 1500);
      await shot(tester, name);
      expect(tester.takeException(), isNull);
      nav.pop();
      await settle(tester, 700);
    }

    await tester.tap(find.byType(RoundButton).first);
    await visit('inbox');
    await tester.tap(
      find.descendant(of: find.byType(SunBar), matching: find.text('More')),
    );
    await settle(tester, 900);
    await shot(tester, 'more');
    for (final name in ['ID card', 'Profile', 'Settings', 'About']) {
      await tester.ensureVisible(find.text(name));
      await tester.pump();
      await tester.tap(find.text(name));
      if (name == 'ID card') {
        await settle(tester, 1200);
        await shot(tester, 'id-front');
        await tester.tap(find.widgetWithText(AppButton, 'Show the code'));
      }
      await visit(name.split(' ').first.toLowerCase());
    }
    await tester.enterText(find.byType(TextField), 'oka');
    await settle(tester, 900);
    await shot(tester, 'more-search');
    expect(find.text('Mr Okafor'), findsOneWidget);
  });

  testWidgets('switching to dark reveals from the switch', (tester) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool()..session.signInAs(Cast.demoFor[Role.student]!);
    await tester.pumpWidget(SundialApp(school: s));
    await settle(tester, 1600);
    await tester.tap(
      find.descendant(of: find.byType(SunBar), matching: find.text('More')),
    );
    await settle(tester, 700);
    await tester.ensureVisible(find.text('Settings'));
    await tester.pump();
    await tester.tap(find.text('Settings'));
    await settle(tester, 1200);
    await tester.tap(find.text('Dark'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 430));
    await shot(tester, 'to-dark');
    await settle(tester, 1500);
    await shot(tester, 'settings-dark');
    expect(s.session.appearance, Appearance.dark);
  });
}
