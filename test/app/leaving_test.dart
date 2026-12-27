import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/app.dart';
import 'package:school_app/app/shell.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/account/account_sheet.dart';
import 'package:school_app/features/account/crowd.dart';
import 'package:school_app/features/account/more.dart';
import 'package:school_app/features/account/welcome.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<School> open(WidgetTester tester, Role role) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool();
    s.session
      ..signInAs(Cast.demoFor[role]!)
      ..learnSun();
    await tester.pumpWidget(SundialApp(school: s));
    await settle(tester, 1200);
    expect(find.byType(RoleShell), findsOneWidget);
    return s;
  }

  for (final role in Role.values) {
    testWidgets('signing out as ${role.name} goes to the welcome page', (
      tester,
    ) async {
      await open(tester, role);
      await tester.tap(find.text('More'));
      await settle(tester, 900);
      // Every tab is alive by now, which is when most can go wrong.
      final button = find.text('Sign out');
      await tester.scrollUntilVisible(
        button,
        600,
        scrollable: find
            .descendant(
              of: find.byType(MorePage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await settle(tester, 300);
      await tester.tap(button);
      await settle(tester, 1500);
      expect(tester.takeException(), isNull);
      expect(find.byType(WelcomePage), findsOneWidget);
      expect(find.byType(RoleShell), findsNothing);
      await shot(tester, 'signed-out-${role.name}');
    });
  }

  testWidgets('someone who is marked as left is signed out', (tester) async {
    final s = await open(tester, Role.student);
    s.directory.setActive(Cast.maya, active: false);
    await settle(tester, 1500);
    expect(tester.takeException(), isNull);
    expect(find.byType(WelcomePage), findsOneWidget);
  });

  testWidgets('the demo shows someone else once its usual faces have left', (
    tester,
  ) async {
    final s = await open(tester, Role.admin);
    for (final id in [Cast.maya, Cast.leo, Cast.anita, Cast.mbeki]) {
      s.directory.setActive(id, active: false);
    }
    // Nobody is at the front desk now, so the principal gets its messages.
    expect(s.directory.firstWithRole(Role.frontDesk).id, Cast.cho);
    await tester.tap(find.text('More'));
    await settle(tester, 900);
    final parent = find.descendant(
      of: find.byType(SwitchPerson),
      matching: find.text(Role.parent.label),
    );
    await tester.scrollUntilVisible(
      parent,
      600,
      scrollable: find
          .descendant(
            of: find.byType(MorePage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await settle(tester, 300);
    expect(tester.widget<Crowd>(find.byType(Crowd)).roles, [
      for (final role in Role.values)
        if (role != Role.frontDesk) role,
    ]);
    await tester.tap(parent);
    await settle(tester, 1500);
    expect(tester.takeException(), isNull);
    expect(s.session.role, Role.parent);
    expect(s.session.me.id, isNot(Cast.anita));
    await shot(tester, 'another-parent');
  });
}
