import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';

const pages = [
  Feature.progress,
  Feature.reportCard,
  Feature.exams,
  Feature.attendance,
  Feature.achievements,
  Feature.houses,
  Feature.mood,
  Feature.planner,
];

void main() {
  setUpAll(loadAppFonts);
  final only = Platform.environment['LOOK'] ?? '';
  for (final page in pages) {
    for (final role in page.roles) {
      final name = 'small-${page.name}-${role.name}';
      if (only.isNotEmpty && !only.split(',').any(name.contains)) continue;
      testWidgets(name, (tester) async {
        useScreen(tester, const Size(320, 3200));
        await pumpPage(
          tester,
          demoSchool(),
          appPages.build(page),
          role: role,
          brightness: Brightness.dark,
          textScale: 1.6,
        );
        await settle(tester, 4500);
        await shot(tester, name);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
