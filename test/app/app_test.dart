import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/app.dart';
import 'package:school_app/app/sun_bar.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/account/account_sheet.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('welcome, choose a role, sign in, look around, switch person', (
    tester,
  ) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool();
    await tester.pumpWidget(SundialApp(school: s));
    await tester.pump();
    for (final (i, ms) in [500, 500, 600, 500, 500, 1000].indexed) {
      for (var t = 0; t < ms; t += 50) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await shot(tester, 'welcome-$i');
    }
    expect(find.text('Student'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);

    // Swipe the hill to the next role, then drag the sun further on.
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await settle(tester, 900);
    expect(find.text('Parent'), findsOneWidget);
    await shot(tester, 'welcome-parent');
    final gesture = await tester.startGesture(const Offset(150, 300));
    await gesture.moveBy(const Offset(30, 0));
    await gesture.moveBy(const Offset(25, 0));
    await tester.pump(const Duration(milliseconds: 60));
    await shot(tester, 'welcome-drag');
    await gesture.up();
    await settle(tester, 900);
    expect(find.text('Principal'), findsWidgets);
    await shot(tester, 'welcome-admin');

    // A wrong password is refused with a reason; the right one gets in.
    await tester.tap(find.text('Continue'));
    await settle(tester, 700);
    await shot(tester, 'signin');
    await tester.enterText(find.byType(TextField).last, 'wrong');
    await tester.tap(find.widgetWithText(AppButton, 'Sign in'));
    await settle(tester, 700);
    expect(find.textContaining('That password is not right'), findsOneWidget);
    expect(s.session.isSignedIn, isFalse);
    await shot(tester, 'signin-wrong');
    await tester.enterText(find.byType(TextField).last, 'sundial');
    await tester.tap(find.widgetWithText(AppButton, 'Sign in'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 420));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 130));
      await shot(tester, 'reveal-$i');
    }
    expect(s.session.role, Role.admin);
    await settle(tester);
    expect(find.text('Good morning, Helen'), findsOneWidget);

    // Every tab opens.
    for (final tab in ['People', 'Insights', 'Chat', 'More', 'Today']) {
      await tester.tap(
        find.descendant(of: find.byType(SunBar), matching: find.text(tab)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      if (tab == 'More') await shot(tester, 'hop');
      await settle(tester, 700);
    }

    // Become the student from the account sheet.
    await tester.tap(find.byType(Avatar).first);
    await settle(tester, 700);
    await shot(tester, 'account-sheet');
    await tester.tap(
      find.descendant(
        of: find.byType(RoleStrip),
        matching: find.text('Student'),
      ),
    );
    await settle(tester);
    expect(s.session.me.id, Cast.demoFor[Role.student]);
    expect(find.text('Good morning, Maya'), findsOneWidget);
    await shot(tester, 'student-today');
  });

}
