import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';
import 'crawl.dart';

void main() {
  setUpAll(loadAppFonts);

  const reader = Reader('a phone', Screens.phone);

  for (final role in Role.values) {
    testWidgets('${role.name}: every page on a phone', (tester) async {
      await crawl(tester, role, reader);
    });
  }
}
