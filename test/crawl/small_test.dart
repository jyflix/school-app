import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';
import 'crawl.dart';

void main() {
  setUpAll(loadAppFonts);

  const reader = Reader(
    'a small phone',
    Screens.small,
    textScale: 1.6,
    look: Appearance.dark,
    top: 20,
    bottom: 0,
  );

  for (final role in Role.values) {
    testWidgets(
      '${role.name}: every page on a small phone with large text in the dark',
      (tester) async {
        await crawl(tester, role, reader);
      },
    );
  }
}
