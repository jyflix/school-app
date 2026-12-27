import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';
import 'crawl.dart';

void main() {
  setUpAll(loadAppFonts);

  const readers = [
    Reader('a phone', Screens.phone),
    Reader(
      'a phone set to bold text',
      Size(360, 800),
      bold: true,
      top: 32,
      bottom: 24,
    ),
  ];

  for (final reader in readers) {
    for (final role in Role.values) {
      testWidgets('${role.name}: every page on ${reader.name}', (tester) async {
        await crawl(tester, role, reader);
      });
    }
  }
}
