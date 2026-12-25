import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';
import 'crawl.dart';

/// Types into every field there is, on the pages and in what their buttons and
/// rows open. With the keyboard up, the field and enough of the page around it
/// must still be in sight.
void main() {
  setUpAll(loadAppFonts);

  const reader = Reader('small phone', Screens.small, top: 20, bottom: 0);
  const keyboard = 216.0;

  for (final role in Role.values) {
    testWidgets('the ${role.name} can see what they type', (tester) async {
      final school = await openApp(tester, role, reader);
      final trouble = <String>[];
      final seen = <String>{};

      Future<void> check(String where) async {
        final fields = find.descendant(
          of: find.byType(Navigator).last,
          matching: find.byType(EditableText),
        );
        for (var i = 0; i < fields.hitTestable().evaluate().length; i++) {
          await tester.tap(fields.hitTestable().at(i), warnIfMissed: false);
          tester.view.viewInsets = const FakeViewPadding(bottom: keyboard);
          await settle(tester, 700);
          final focused = FocusManager.instance.primaryFocus?.context;
          final box = focused?.findRenderObject();
          if (box is RenderBox && box.hasSize) {
            seen.add('$where, field ${i + 1}');
            final at = box.localToGlobal(Offset.zero) & box.size;
            final line = tester.view.physicalSize.height - keyboard;
            if (at.top < 0 || at.top + 18 > line) {
              trouble.add('$where, field ${i + 1}: out of sight at $at');
            }
          }
          // What the page takes off for the keyboard, it takes off once.
          final room =
              tester.getSize(topPage).height -
              MediaQuery.viewInsetsOf(tester.element(topPage)).bottom;
          if (room < 150) {
            trouble.add('$where, field ${i + 1}: only $room of the page left');
          }
          for (
            Object? e = tester.takeException();
            e != null;
            e = tester.takeException()
          ) {
            trouble.add('$where, field ${i + 1}: $e');
          }
          FocusManager.instance.primaryFocus?.unfocus();
          tester.view.viewInsets = FakeViewPadding.zero;
          await settle(tester, 500);
        }
      }

      for (final feature in featuresFor(role)) {
        await openFresh(tester, school, role, feature);
        await check(feature.name);
        for (final label in thingsToPress(buttons: 8, rows: 3)) {
          await openFresh(tester, school, role, feature);
          final it = pressable(label);
          if (it.evaluate().isEmpty) continue;
          await tester.ensureVisible(it.first);
          await settle(tester, 300);
          await tester.tap(it.first, warnIfMissed: false);
          await settle(tester, 1000);
          await check('${feature.name}, "$label"');
        }
      }
      expect(trouble, isEmpty, reason: trouble.join('\n'));
      // It has to have found them, too.
      expect(seen.length, greaterThan(10));
    }, timeout: const Timeout(Duration(minutes: 10)));
  }
}
