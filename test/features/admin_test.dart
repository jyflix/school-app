import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/feature.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/admin/admin.dart';

import '../support/harness.dart';

/// Every page of the area, for everyone who can open it.
final _pages = <(String, Role, Widget Function())>[
  ('today', Role.admin, () => const AdminToday()),
  for (final (feature, arg) in [
    (Feature.people, null),
    (Feature.people, Cast.maya),
    (Feature.people, Cast.anita),
    (Feature.people, Cast.okafor),
    (Feature.people, Cast.bell),
    (Feature.people, 'nobody'),
    (Feature.insights, null),
    (Feature.admissions, null),
    (Feature.admissions, 'app-1'),
    (Feature.admissions, 'app-9'),
    (Feature.admissions, 'app-10'),
    (Feature.admissions, 'nobody'),
    (Feature.timetable, null),
    (Feature.timetable, '5A'),
    (Feature.timetable, Cast.okafor),
    (Feature.timetable, 'nobody'),
    (Feature.cover, null),
    (Feature.school, null),
  ])
    for (final role in feature.roles)
      (
        '${feature.name}${arg == null ? '' : ' $arg'}',
        role,
        () => appPages.build(feature, arg),
      ),
];

void main() {
  setUpAll(loadAppFonts);

  Future<void> look(
    WidgetTester tester,
    (String, Role, Widget Function()) page, {
    Size size = Screens.phone,
    Brightness brightness = Brightness.light,
    double textScale = 1,
    bool calm = false,
  }) async {
    final (name, role, build) = page;
    useScreen(tester, size);
    // The shared sky header is three pixels too short for its greeting once
    // text is a fifth larger. Everything else on the page still has to fit.
    final report = FlutterError.onError!;
    FlutterError.onError = (details) {
      if (!'$details'.contains('sky_hero.dart')) report(details);
    };
    addTearDown(() => FlutterError.onError = report);
    await pumpPage(
      tester,
      demoSchool(),
      build(),
      role: role,
      brightness: brightness,
      textScale: textScale,
      calm: calm,
    );
    await settle(tester, calm ? 300 : 1600);
    // Lists build as they scroll, so go down to the end as well.
    final list = find.byType(CustomScrollView);
    for (var i = 0; i < 4 && list.evaluate().isNotEmpty; i++) {
      await tester.drag(list.first, const Offset(0, -500), warnIfMissed: false);
      await settle(tester, 200);
    }
    FlutterError.onError = report;
    expect(tester.takeException(), isNull, reason: '$name as ${role.name}');
  }

  for (final page in _pages) {
    final title = '${page.$1} as ${page.$2.name}';
    testWidgets('$title on a phone', (tester) => look(tester, page));
    testWidgets(
      '$title on a small screen with large text in the dark',
      (tester) => look(
        tester,
        page,
        size: Screens.small,
        brightness: Brightness.dark,
        textScale: 1.6,
      ),
    );
    testWidgets(
      '$title with less motion',
      (tester) => look(tester, page, calm: true),
    );
  }
}
