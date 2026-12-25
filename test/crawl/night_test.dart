import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';

/// Phones keep an app open for days. Whatever page was left open has to say the
/// same as one that is opened fresh.
void main() {
  setUpAll(loadAppFonts);

  /// The words on the page, without the icons.
  List<String> words() => [
    for (final e in find.byType(RichText).evaluate())
      if ((e.renderObject! as RenderParagraph).text.toPlainText(
            includePlaceholders: false,
          )
          case final text
          when text.trim().isNotEmpty && text.runes.first < 0xE000)
        text,
  ];

  for (final (span, from, to) in [
    ('overnight', DateTime(2026, 3, 17, 15, 50), DateTime(2026, 3, 18, 6, 57)),
    ('all day', DateTime(2026, 3, 17, 10, 24), DateTime(2026, 3, 17, 14, 45)),
  ]) {
    for (final MapEntry(key: role, value: who) in Cast.demoFor.entries) {
      testWidgets('pages the ${role.name} leaves open $span keep up', (
        tester,
      ) async {
        useScreen(tester, const Size(390, 3000));
        final behind = <String>[];
        for (final feature in Feature.values) {
          if (!feature.roles.contains(role)) continue;
          final (school, advance) = tickingSchool(from);
          school.session.signInAs(who);

          Future<void> open() async {
            await pumpPage(tester, school, appPages.build(feature), calm: true);
            await settle(tester, 600);
          }

          await open();
          advance(to.difference(from));
          school.clock.wake();
          await settle(tester, 900);
          final left = words();
          await tester.pumpWidget(const SizedBox());
          await open();
          final fresh = words();
          if (left.join('|') != fresh.join('|')) {
            behind.add(
              '${feature.name} says ${left.toSet().difference(fresh.toSet())}'
              ' and not ${fresh.toSet().difference(left.toSet())}',
            );
          }
          await tester.pumpWidget(const SizedBox());
        }
        expect(behind, isEmpty);
      });
    }
  }
}
