import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';
import 'crawl.dart';

void main() {
  setUpAll(loadAppFonts);

  test('every feature has a page', () {
    expect([
      for (final f in Feature.values)
        if (!appPages.has(f)) f.name,
    ], isEmpty);
  });

  // A link that leads nowhere is the kind of thing nobody notices until a
  // parent taps a notification, so each one in the demo is followed.
  for (final role in Role.values) {
    testWidgets('${role.name}: every notification leads somewhere', (
      tester,
    ) async {
      final school = await openApp(
        tester,
        role,
        const Reader('a phone', Screens.phone),
      );
      final navigator = tester.state<NavigatorState>(
        find.byType(Navigator).last,
      );
      final problems = <String>[];
      final links = {
        for (final note in school.inbox.forPerson(school.session.me.id))
          ?note.link,
      };
      for (final link in links) {
        final split = link.split(':');
        final feature = Feature.values.asNameMap()[split.first];
        if (feature == null) {
          problems.add('$link names no feature');
          continue;
        }
        navigator.context.openLink(link);
        await settle(tester, 1000);
        final error = tester.takeException();
        if (error != null) problems.add('$link: $error');
        final empty = find.descendant(
          of: topPage,
          matching: find.byType(EmptyState),
        );
        if (split.length > 1 && empty.evaluate().isNotEmpty) {
          final title = tester.widget<EmptyState>(empty.first).title;
          problems.add('$link opens an empty page: $title');
        }
        navigator.popUntil((r) => r.isFirst);
        await settle(tester, 500);
      }
      expect(problems, isEmpty, reason: problems.join('\n'));
    });
  }
}
