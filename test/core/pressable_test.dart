import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/core/core.dart';

import '../support/harness.dart';

// The one kind of button that everything in the app is made of, for people who
// do not tap it with a finger.

void main() {
  setUpAll(loadAppFonts);

  Future<void> show(WidgetTester tester, Widget child) async {
    useScreen(tester, Screens.phone);
    await pumpPage(tester, demoSchool(), Material(child: Center(child: child)));
  }

  testWidgets('is pressed with Enter and Space, in a browser as well', (
    tester,
  ) async {
    var pressed = 0;
    await show(
      tester,
      Pressable(onTap: () => pressed++, child: const Text('Go')),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(pressed, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(pressed, 2);
    // What Enter means in a browser.
    Actions.invoke(
      tester.element(find.text('Go')),
      const ButtonActivateIntent(),
    );
    expect(pressed, 3);
  });

  testWidgets('says that the keyboard is on it, with a name of its own too', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await show(
      tester,
      Pressable(
        onTap: () {},
        label: 'Call the office',
        excludeChildSemantics: true,
        child: const Text('555 0100'),
      ),
    );
    final node = find.semantics.byLabel('Call the office');
    expect(find.semantics.byLabel(RegExp('555')), findsNothing);
    expect(
      node,
      isSemantics(
        isButton: true,
        isEnabled: true,
        isFocusable: true,
        isFocused: false,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(node, isSemantics(isFocusable: true, isFocused: true));
    handle.dispose();
  });

  testWidgets('has a ring that can be told from it', (tester) async {
    await show(
      tester,
      Pressable(
        onTap: () {},
        radius: 0,
        ring: Colors.white,
        ringGap: 3,
        child: Container(width: 100, height: 40, color: Colors.white),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final ring = tester
        .widgetList<DecoratedBox>(
          find.descendant(
            of: find.byType(Pressable),
            matching: find.byType(DecoratedBox),
          ),
        )
        .map((box) => box.decoration)
        .whereType<BoxDecoration>()
        .map((it) => it.border)
        .whereType<Border>()
        .single;
    // Three pixels of whatever is behind the two.
    expect(ring.top.strokeInset, closeTo(-3, .001));
    expect(ring.top.strokeOutset, closeTo(3 + ring.top.width, .001));
  });

  testWidgets('a sheet is closed by something called Close', (tester) async {
    final handle = tester.ensureSemantics();
    useScreen(tester, Screens.phone);
    await pumpPage(
      tester,
      demoSchool(),
      Builder(
        builder: (context) => Center(
          child: AppButton(
            'Open',
            onPressed: () => showSheet<void>(
              context,
              title: 'A sheet',
              builder: (_) => const Text('Words'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await settle(tester, 900);
    expect(find.text('Words'), findsOneWidget);
    tester.semantics.tap(find.semantics.byLabel('Close'));
    await settle(tester, 900);
    expect(find.text('Words'), findsNothing);
    handle.dispose();
  });
}
