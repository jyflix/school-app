import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';

/// Every page in this area, with each role that can open it.
const _pages = <(Role, Feature, String?)>[
  (Role.student, Feature.homework, null),
  // Not started, started, handed in, and marked.
  (Role.student, Feature.homework, 'hw-8b-math'),
  (Role.student, Feature.homework, 'hw-8b-lab'),
  (Role.student, Feature.homework, 'hw-8b-spa'),
  (Role.student, Feature.homework, 'hw-8b-web'),
  (Role.parent, Feature.homework, null),
  (Role.parent, Feature.homework, 'hw-8b-math'),
  (Role.parent, Feature.homework, 'hw-8b-lab'),
  (Role.parent, Feature.homework, 'hw-8b-spa'),
  (Role.parent, Feature.homework, 'hw-8b-geo'),
  // About the child who is not the one picked.
  (Role.parent, Feature.homework, 'hw-5a-spell'),
  (Role.teacher, Feature.homework, null),
  (Role.teacher, Feature.homework, 'new'),
  (Role.teacher, Feature.homework, 'new-8B'),
  (Role.teacher, Feature.homework, 'hw-8b-lab'),
  (Role.teacher, Feature.homework, 'hw-8b-web'),
  (Role.teacher, Feature.homework, 'hw-8a-matter'),
  (Role.teacher, Feature.marking, null),
  (Role.teacher, Feature.marking, 'hw-8a-matter'),
  (Role.teacher, Feature.marking, 'hw-7a-circuits'),
  // Nothing left to mark, and one that has its marks.
  (Role.teacher, Feature.marking, 'hw-8b-web'),
  (Role.teacher, Feature.marking, 'hw-8b-web/stu-maya'),
];

String _name((Role, Feature, String?) page) =>
    '${page.$1.name} ${page.$2.name}${page.$3 == null ? '' : ':${page.$3}'}';

String _file(String start, (Role, Feature, String?) page) =>
    '$start-${_name(page).replaceAll(RegExp('[ :/]'), '-')}';

void main() {
  setUpAll(loadAppFonts);

  group('opens on a phone:', () {
    for (final page in _pages) {
      testWidgets(_name(page), (tester) async {
        useScreen(tester, Screens.phone);
        final (role, feature, arg) = page;
        for (final look in Brightness.values.reversed) {
          await pumpPage(
            tester,
            demoSchool(),
            KeyedSubtree(
              key: ValueKey(look),
              child: appPages.build(feature, arg),
            ),
            role: role,
            brightness: look,
          );
          await settle(tester);
          await shot(tester, _file(look.name, page));
          expect(tester.takeException(), isNull);
        }
      });
    }
  });

  group('small screen, large text, dark, then calm:', () {
    for (final page in _pages) {
      testWidgets(_name(page), (tester) async {
        useScreen(tester, Screens.small);
        final (role, feature, arg) = page;
        for (final calm in [false, true]) {
          await pumpPage(
            tester,
            demoSchool(),
            KeyedSubtree(
              key: ValueKey(calm),
              child: appPages.build(feature, arg),
            ),
            role: role,
            brightness: Brightness.dark,
            textScale: 1.6,
            calm: calm,
          );
          await settle(tester, calm ? 300 : 2200);
          if (!calm) await shot(tester, _file('small', page));
          expect(tester.takeException(), isNull);
        }
      });
    }
  });

  group('fits a tablet:', () {
    for (final page in _pages) {
      testWidgets(_name(page), (tester) async {
        useScreen(tester, Screens.tablet);
        await pumpPage(
          tester,
          demoSchool(),
          appPages.build(page.$2, page.$3),
          role: page.$1,
        );
        await settle(tester);
        await shot(tester, _file('tablet', page));
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('a link to something that is not there:', () {
    for (final (role, feature, arg) in [
      (Role.student, Feature.homework, 'nope'),
      // Real, but for another class.
      (Role.student, Feature.homework, 'hw-8a-matter'),
      (Role.parent, Feature.homework, 'nope'),
      (Role.teacher, Feature.homework, 'nope'),
      (Role.teacher, Feature.marking, 'nope'),
      (Role.teacher, Feature.marking, 'nope/stu-maya'),
      // Real, but set by another teacher.
      (Role.teacher, Feature.marking, 'hw-8b-math'),
      // Students and parents cannot set homework.
      (Role.student, Feature.homework, 'new'),
    ]) {
      testWidgets('${role.name} ${feature.name}:$arg', (tester) async {
        useScreen(tester, Screens.phone);
        await pumpPage(
          tester,
          demoSchool(),
          appPages.build(feature, arg),
          role: role,
        );
        await settle(tester);
        expect(find.text('That homework is gone'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
