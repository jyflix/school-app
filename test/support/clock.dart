import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/data/data.dart';

import 'harness.dart';

/// Leaves a page open until [until], and checks that it then says the same as
/// one that is opened at that time.
Future<void> expectToFollowTheClock(
  WidgetTester tester,
  (School, void Function(Duration)) ticking,
  Feature feature, {
  required String who,
  required DateTime until,
  String? arg,
}) async {
  final (school, advance) = ticking;
  school.session.signInAs(who);
  useScreen(tester, const Size(390, 3000));
  Future<void> open() async {
    await pumpPage(
      tester,
      school,
      appPages.build(feature, arg),
      role: school.session.role,
      calm: true,
    );
    await settle(tester, 1500);
  }

  await open();
  advance(until.difference(school.clock.now));
  school.clock.wake();
  await settle(tester, 1500);
  final stayed = _words();
  await tester.pumpWidget(const SizedBox());
  await open();
  expect(stayed, _words());
}

/// Everything on the page, but for the greeting above it.
List<String> _words() => [
  for (final e in find.byType(RichText).evaluate())
    if ((e.renderObject! as RenderParagraph).text.toPlainText(
          includePlaceholders: false,
        )
        case final words when !words.startsWith('Good '))
      words,
];
