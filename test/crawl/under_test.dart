import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/app.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';

/// Pages stay alive underneath the one on top of them. Whatever happens to
/// them there must not go wrong where nobody can see it.
void main() {
  setUpAll(loadAppFonts);

  for (final role in Role.values) {
    testWidgets('every page of the ${role.name} can lie under another', (
      tester,
    ) async {
      useScreen(tester, Screens.phone);
      // Large text makes pages longer than the screen, so some of each page
      // is out of sight in two ways.
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final (school, wait) = tickingSchool();
      school.session
        ..signInAs(Cast.demoFor[role]!)
        ..learnSun();
      await tester.pumpWidget(SundialApp(school: school));
      await settle(tester, 2500);

      // Short steps, because some trouble only shows between two frames.
      Future<void> frames(int count) async {
        for (var i = 0; i < count; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      final wrong = <String>{};
      var doing = '';
      final report = FlutterError.onError;
      FlutterError.onError = (details) =>
          wrong.add('$doing: ${details.exceptionAsString()}');
      final nav = tester.state<NavigatorState>(find.byType(Navigator).last);
      final pages = {
        ...Feature.tabsFor(role).skip(1).where((f) => f != Feature.more),
        ...Feature.values.where((f) => f.roles.contains(role)),
      };
      for (final page in pages) {
        doing = 'opening ${page.name}';
        nav.context.open(page);
        await frames(16);
        nav.context.open(Feature.about);
        await frames(16);
        doing = 'the keyboard above ${page.name}';
        tester.view.viewInsets = const FakeViewPadding(bottom: 320);
        await frames(6);
        tester.view.viewInsets = FakeViewPadding.zero;
        await frames(6);
        doing = 'time passing above ${page.name}';
        wait(const Duration(minutes: 2));
        school.clock.wake();
        await frames(6);
        doing = 'going back from ${page.name}';
        nav.popUntil((route) => route.isFirst);
        await frames(14);
      }
      FlutterError.onError = report;
      expect(wrong, isEmpty);
    });
  }
}
