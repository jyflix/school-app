import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/app.dart';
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
}
