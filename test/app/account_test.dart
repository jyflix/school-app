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

  testWidgets('the search also finds how to be somebody else', (tester) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool()..session.signInAs(Cast.maya);
    await tester.pumpWidget(SundialApp(school: s));
    await settle(tester, 1600);
    Future<List<String>> found(String words) async {
      await tester.tap(
        find.descendant(of: find.byType(SunBar), matching: find.text('More')),
      );
      await settle(tester, 700);
      await tester.enterText(find.byType(TextField), words);
      await settle(tester, 700);
      return [
        for (final row in tester.widgetList<RowTile>(find.byType(RowTile)))
          row.title,
      ];
    }

    for (final words in [
      'switch',
      'switch role',
      'change',
      'look around as',
      'someone else',
      'be a principal',
      'principals',
      'roles',
      'log in',
      'login',
    ]) {
      expect(await found(words), ['Switch person'], reason: words);
    }
    expect(await found('Teacher'), ['Ask a teacher', 'Switch person']);
    expect((await found('si')).first, 'Sign out');
    for (final words in ['log out', 'log off', 'logout', 'signout']) {
      expect(await found(words), ['Sign out'], reason: words);
    }
    expect(await found('bus school'), ['School bus']);

    await found('switch');
    await tester.tap(find.text('Switch person'));
    await settle(tester, 700);
    await tester.tap(find.text('Librarian'));
    await settle(tester, 1500);
    expect(s.session.me.id, Cast.duarte);
    await found('sign out');
    await tester.tap(find.text('Sign out'));
    await settle(tester, 1500);
    expect(s.session.isSignedIn, isFalse);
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
