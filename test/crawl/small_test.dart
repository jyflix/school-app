import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';
import 'crawl.dart';

void main() {
  setUpAll(loadAppFonts);

  const readers = [
    Reader(
      'a small phone with large text in the dark',
      Screens.small,
      textScale: 1.6,
      look: Appearance.dark,
      top: 20,
      bottom: 0,
    ),
    // Just short of the size at which rows and buttons make more room.
    Reader(
      'a small phone with slightly larger text',
      Screens.small,
      textScale: 1.2,
      top: 20,
      bottom: 0,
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
