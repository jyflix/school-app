import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';
import 'crawl.dart';

void main() {
  setUpAll(loadAppFonts);

  const reader = Reader('a tablet', Size(1194, 834), top: 24, bottom: 20);

  for (final role in Role.values) {
    testWidgets('${role.name}: every page on a tablet on its side', (
      tester,
    ) async {
      await crawl(tester, role, reader);
    });
  }
}
