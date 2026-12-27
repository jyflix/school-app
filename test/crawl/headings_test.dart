import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';
import 'crawl.dart';

/// Somebody who listens to a page jumps from heading to heading. So the first
/// thing that counts as one is what the page is about, and every part of it has
/// one of its own.
void main() {
  setUpAll(loadAppFonts);

  for (final role in Role.values) {
    testWidgets('each page tells the ${role.name} what it is about', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final school = await openApp(
        tester,
        role,
        const Reader('phone', Screens.phone),
      );
      final trouble = <String>[];
      for (final feature in featuresFor(role)) {
        await openFresh(tester, school, role, feature);
        final headings = [
          for (final node in tester.semantics.simulatedAccessibilityTraversal())
            if (node.getSemanticsData() case final it when it.headingLevel > 0)
              (it.headingLevel, it.label),
        ];
        if (headings.firstOrNull?.$1 != 1 ||
            headings.where((it) => it.$1 == 1).length > 1) {
          trouble.add('${feature.name}: $headings');
        }
      }
      expect(trouble, isEmpty, reason: trouble.join('\n'));
      handle.dispose();
    });
  }
}
