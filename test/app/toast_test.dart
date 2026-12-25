import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/app.dart';
import 'package:school_app/app/contact.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<BuildContext> open(
    WidgetTester tester,
    Role role,
    Feature page, {
    Size size = Screens.phone,
    double text = 1,
  }) async {
    useScreen(tester, size);
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final s = demoSchool();
    s.session
      ..signInAs(Cast.demoFor[role]!)
      ..learnSun();
    await tester.pumpWidget(SundialApp(school: s));
    await settle(tester, 1200);
    final nav = tester.state<NavigatorState>(find.byType(Navigator).last);
    nav.context.open(page);
    await settle(tester);
    return nav.context;
  }

  final toast = find.textContaining('A message');

  for (final (role, page) in [
    (Role.frontDesk, Feature.visitors),
    (Role.accountant, Feature.invoices),
    (Role.admin, Feature.people),
    (Role.librarian, Feature.books),
  ]) {
    for (final (size, text) in [(Screens.phone, 1.0), (Screens.small, 1.6)]) {
      testWidgets(
        'a message leaves the button on ${page.name} free, at text size $text',
        (tester) async {
          final context = await open(
            tester,
            role,
            page,
            size: size,
            text: text,
          );
          final button = find.byType(FloatingAction);
          expect(button, findsOneWidget);
          Toast.show(
            context,
            'A message that is long enough to reach across the page',
            action: 'Undo',
          );
          await settle(tester, 900);
          expect(
            tester.getRect(toast).overlaps(tester.getRect(button)),
            isFalse,
          );
          await shot(tester, 'toast-${page.name}-$text');
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('a message moves when the page underneath changes', (
    tester,
  ) async {
    final context = await open(tester, Role.frontDesk, Feature.visitors);
    Toast.show(context, 'A message', action: 'Undo');
    await settle(tester, 700);
    final high = tester.getCenter(toast).dy;
    await tester.tap(find.text('Today'));
    await settle(tester, 900);
    expect(tester.getCenter(toast).dy, greaterThan(high + 20));
  });

  testWidgets('Undo sends the message away at once', (tester) async {
    final context = await open(tester, Role.student, Feature.today);
    var undone = 0;
    Toast.show(context, 'A message', action: 'Undo', onAction: () => undone++);
    await settle(tester, 700);
    await tester.tap(find.text('Undo'));
    await tester.pump();
    for (var ms = 0; ms < 240; ms += 20) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(undone, 1);
    expect(toast, findsNothing);
  });

  testWidgets('a message stays as long as it takes to read', (tester) async {
    final context = await open(tester, Role.student, Feature.today);
    Toast.show(context, 'A message');
    await settle(tester, 3400);
    expect(toast, findsNothing);

    Toast.show(
      context,
      'A message that says rather more, and so needs more time than that',
    );
    await settle(tester, 4600);
    expect(toast, findsOneWidget);
    await settle(tester, 1200);
    expect(toast, findsNothing);
  });

  testWidgets('a message waits for whoever has the screen read out', (
    tester,
  ) async {
    final context = await open(tester, Role.student, Feature.today);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pump();
    Toast.show(context, 'A message', action: 'Undo');
    await settle(tester, 12000);
    expect(find.text('Undo'), findsOneWidget);
    await settle(tester, 4500);
    expect(toast, findsNothing);
  });

  for (final (size, text) in [(Screens.phone, 1.0), (Screens.small, 1.6)]) {
    testWidgets(
      'an address and a number can be copied where nothing opens them, at '
      'text size $text',
      (tester) async {
        final copied = <String>[];
        final messenger = tester.binding.defaultBinaryMessenger;
        const opener = MethodChannel('plugins.flutter.io/url_launcher');
        messenger
          ..setMockMethodCallHandler(opener, (_) async => false)
          ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              copied.add((call.arguments as Map)['text'] as String);
            }
            return null;
          });
        addTearDown(
          () => messenger
            ..setMockMethodCallHandler(opener, null)
            ..setMockMethodCallHandler(SystemChannels.platform, null),
        );
        final context = await open(
          tester,
          Role.frontDesk,
          Feature.today,
          size: size,
          text: text,
        );
        Future<void> copy(String words) async {
          await settle(tester, 700);
          final message = find.textContaining(words);
          expect(
            tester
                .renderObject<RenderParagraph>(
                  find.descendant(
                    of: message,
                    matching: find.byType(RichText),
                    matchRoot: true,
                  ),
                )
                .didExceedMaxLines,
            isFalse,
          );
          await shot(tester, 'toast-copy-${words.substring(0, 2)}-$text');
          await tester.tap(find.text('Copy'));
          await settle(tester, 700);
          expect(message, findsNothing);
          expect(find.text('Copied'), findsOneWidget);
          await settle(tester, 3400);
        }

        await callNumber(context, '+27 82 555 0142');
        await copy('cannot make calls');
        await sendEmail(context, 'bartholomew.featherstone@larkfield.school');
        await copy('No mail app');
        expect(copied, [
          '+27 82 555 0142',
          'bartholomew.featherstone@larkfield.school',
        ]);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
