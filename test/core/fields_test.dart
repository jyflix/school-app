import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/community/helpdesk_page.dart';
import 'package:school_app/features/community/new_poll_page.dart';

import '../support/harness.dart';

// The key on the phone's keyboard that goes on to the next text box.

void main() {
  setUpAll(loadAppFonts);

  /// The label or hint of the box being typed in.
  String? typingIn() {
    AppField? box;
    FocusManager.instance.primaryFocus?.context?.visitAncestorElements((e) {
      if (e.widget case final AppField f) box = f;
      return box == null;
    });
    return box?.label ?? box?.hint;
  }

  Future<void> press(WidgetTester tester, TextInputAction key) async {
    expect(tester.testTextInput.setClientArgs!['inputAction'], '$key');
    await tester.testTextInput.receiveAction(key);
    await settle(tester, 600);
  }

  testWidgets('next goes from box to box, over the buttons between', (
    tester,
  ) async {
    useScreen(tester, Screens.phone);
    await pumpPage(
      tester,
      demoSchool(),
      PageFrame(
        title: 'A form',
        children: [
          const AppField(label: 'First'),
          AppButton('A button', onPressed: () {}),
          Row(
            children: [
              Expanded(
                child: AppField(
                  label: 'Left',
                  trailing: IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () {},
                  ),
                ),
              ),
              const Expanded(child: AppField(label: 'Right')),
            ],
          ),
          Choices<int>(
            options: const [(1, 'One'), (2, 'Two')],
            value: 1,
            onChanged: (_) {},
          ),
          const Unfold(open: false, child: AppField(label: 'Folded away')),
          const AppField(label: 'Last'),
          AppButton('Save', onPressed: () {}),
        ],
      ),
    );
    await settle(tester);
    await tester.showKeyboard(find.byType(TextField).first);
    await settle(tester, 300);
    for (final label in ['First', 'Left', 'Right', 'Last']) {
      expect(typingIn(), label);
      expect(tester.testTextInput.isVisible, isTrue);
      await press(tester, TextInputAction.next);
    }
    expect(typingIn(), isNull);
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('a request for help goes on to its second box', (tester) async {
    useScreen(tester, Screens.phone);
    await pumpPage(tester, demoSchool(), const HelpdeskPage());
    await settle(tester);
    await tester.tap(find.text('Ask for help'));
    await settle(tester);
    await tester.showKeyboard(find.byType(TextField).first);
    await press(tester, TextInputAction.next);
    expect(typingIn(), 'Anything else? (optional)');
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('a poll goes from choice to choice, and ends with done', (
    tester,
  ) async {
    useScreen(tester, Screens.phone);
    await pumpPage(
      tester,
      demoSchool(),
      const NewPollPage(),
      role: Role.teacher,
    );
    await settle(tester);
    await tester.tap(find.text('Add a choice'));
    await settle(tester, 800);
    await tester.showKeyboard(find.widgetWithText(TextField, 'Choice 1'));
    await press(tester, TextInputAction.next);
    expect(typingIn(), 'Choice 2');
    await press(tester, TextInputAction.next);
    expect(typingIn(), 'Choice 3');
    await press(tester, TextInputAction.done);
    expect(tester.testTextInput.isVisible, isFalse);
  });
}
