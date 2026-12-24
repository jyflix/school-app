import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/mood.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<School> open(WidgetTester tester, Feature f, Role role,
      {Brightness b = Brightness.light, Size size = const Size(390, 844)}) async {
    useScreen(tester, size);
    final s = demoSchool();
    await pumpPage(tester, s, appPages.build(f), role: role, brightness: b);
    await settle(tester, 2600);
    return s;
  }

  testWidgets('planner frames', (tester) async {
    await open(tester, Feature.planner, Role.student, size: const Size(390, 700));
    await tester.tap(find.bySemanticsLabel('Tick off Practise clarinet for 20 minutes'));
    await tester.pump();
    var at = 0;
    for (final (i, ms) in const [120, 320, 560, 900, 1150, 1300, 1420, 1700].indexed) {
      while (at < ms) {
        await tester.pump(const Duration(milliseconds: 20));
        at += 20;
      }
      await shot(tester, 'tick-$i');
    }
  });

  testWidgets('weather frames', (tester) async {
    await open(tester, Feature.mood, Role.student, size: const Size(390, 700));
    Future<void> pick(String name, String as) async {
      await tester.tap(find.descendant(of: find.byType(MoodPicker), matching: find.text(name)));
      await tester.pump();
      var at = 0;
      for (final (i, ms) in const [250, 600, 1000, 1600].indexed) {
        while (at < ms) {
          await tester.pump(const Duration(milliseconds: 20));
          at += 20;
        }
        await shot(tester, '$as-$i');
      }
    }
    await pick('Stormy', 'storm');
    await pick('Sunny', 'sunny');
    await pick('Rainy', 'rainy');
    await pick('Cloudy', 'cloudy');
    await pick('Fair', 'fair');
  });

  testWidgets('viewer frames', (tester) async {
    await open(tester, Feature.achievements, Role.student);
    await tester.tap(find.text('Full marks'));
    await tester.pump();
    var at = 0;
    for (final (i, ms) in const [80, 160, 260, 360, 480, 1400].indexed) {
      while (at < ms) {
        await tester.pump(const Duration(milliseconds: 20));
        at += 20;
      }
      await shot(tester, 'view-$i');
    }
    await tester.tap(roundButton('Close'));
    await settle(tester, 900);
    await tester.ensureVisible(find.text('Deep work'));
    await settle(tester, 500);
    await tester.tap(find.text('Deep work'));
    await settle(tester, 2000);
    await shot(tester, 'view-deep');
  });
}
