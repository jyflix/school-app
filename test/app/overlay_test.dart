import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/data/data.dart';

import '../crawl/crawl.dart';
import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('text that flies above the pages looks like the rest', (
    tester,
  ) async {
    await openApp(tester, Role.parent, const Reader('phone', Screens.phone));
    final overlay = tester.state<OverlayState>(find.byType(Overlay).first);
    final entry = OverlayEntry(
      builder: (_) => const Center(child: Text('Folded letter')),
    );
    addTearDown(entry.dispose);
    overlay.insert(entry);
    await tester.pump();

    final style = tester
        .widget<RichText>(
          find.descendant(
            of: find.text('Folded letter'),
            matching: find.byType(RichText),
          ),
        )
        .text
        .style!;
    expect(style.decoration, anyOf(isNull, TextDecoration.none));
    expect(style.fontSize, lessThan(20));
    entry.remove();
  });
}
