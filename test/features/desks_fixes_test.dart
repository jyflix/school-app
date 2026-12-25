import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/app/shell.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await settle(tester, 300);
  await tester.tap(finder.first);
  await settle(tester, 900);
}

void main() {
  setUpAll(loadAppFonts);

  group('a pass to leave early', () {
    late School s;
    late void Function(Duration) wait;
    late GatePass pass;
    setUp(() {
      (s, wait) = tickingSchool();
      pass = s.frontDesk.createPass(
        studentId: Cast.maya,
        createdBy: Cast.anita,
        pickupBy: 'Anita Fernandes',
        relation: 'Mother',
        pickupAt: DateTime(2026, 3, 17, 11, 30),
        reason: 'Dentist.',
      );
    });

    for (final (size, scale, dark) in [
      (Screens.phone, 1.0, false),
      (Screens.phone, 1.0, true),
      (Screens.small, 1.6, false),
    ]) {
      testWidgets('is on the student\'s Today, $size, dark: $dark', (
        tester,
      ) async {
        useScreen(tester, size);
        await pumpPage(
          tester,
          s,
          appPages.build(Feature.today),
          textScale: scale,
          brightness: dark ? Brightness.dark : Brightness.light,
        );
        await settle(tester);
        final row = find.text('Leaving at 11:30 am');
        await tester.ensureVisible(row);
        await settle(tester, 300);
        await shot(tester, 'leaving-${size.width.toInt()}-$dark');
        // They will be gone by then.
        expect(find.textContaining('Lunch at'), findsNothing);
        expect(find.text('No lunch ordered'), findsNothing);
        expect(find.textContaining(' bus'), findsNothing);
        await _tap(tester, row);
        expect(find.text('Meet Anita Fernandes at the front desk.'), findsOne);
      });
    }

    testWidgets('is not on Today once it is off', (tester) async {
      s.frontDesk.cancelPass(pass.id);
      useScreen(tester, Screens.phone);
      await pumpPage(tester, s, appPages.build(Feature.today));
      await settle(tester);
      expect(find.textContaining('Leaving at'), findsNothing);
    });

    testWidgets('says so when its time has passed', (tester) async {
      wait(const Duration(hours: 2));
      useScreen(tester, Screens.phone);
      await pumpPage(tester, s, appPages.build(Feature.gatePass, pass.id));
      await settle(tester);
      expect(find.textContaining('It was due at 11:30 am.'), findsOneWidget);
      expect(find.textContaining('Meet Anita'), findsNothing);
      await shot(tester, 'pass-late');
      wait(const Duration(days: 1));
      s.clock.wake();
      await settle(tester, 600);
      expect(find.textContaining('Nobody used this pass.'), findsOneWidget);
    });
  });

  testWidgets('All passes shows the list, and Check a pass the code', (
    tester,
  ) async {
    final s = demoSchool();
    useScreen(tester, const Size(390, 1600));
    await pumpPage(
      tester,
      s,
      appPages.build(Feature.today),
      role: Role.frontDesk,
    );
    await settle(tester);
    await _tap(tester, find.text('All passes'));
    expect(find.text('Leaving today'), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await settle(tester, 900);
    await _tap(tester, find.text('Check a pass'));
    expect(find.text('Leaving today'), findsNothing);
    expect(find.textContaining('six digits'), findsOneWidget);
  });

  testWidgets('Lend always opens lending, wherever the Desk tab was left', (
    tester,
  ) async {
    final s = demoSchool();
    useScreen(tester, Screens.phone);
    await pumpPage(tester, s, const RoleShell(), role: Role.librarian);
    await settle(tester);
    await _tap(tester, find.text('Desk'));
    await _tap(tester, find.text('Take back'));
    expect(find.textContaining('Soonest due first'), findsOneWidget);
    await _tap(tester, find.text('Today'));
    await _tap(tester, find.text('Lend'));
    expect(find.textContaining('Soonest due first'), findsNothing);
  });

  testWidgets('a copy kept for someone is not called out', (tester) async {
    final s = demoSchool();
    final book = s.library.books.firstWhere(
      (b) =>
          s.library.available(b.id) == 0 &&
          s.library.queueFor(b.id).any((r) => r.ready) &&
          s.library.reservationOf(b.id, Cast.maya) == null,
    );
    useScreen(tester, Screens.phone);
    await pumpPage(tester, s, appPages.build(Feature.library, book.id));
    await settle(tester);
    await shot(tester, 'book-kept');
    expect(find.textContaining('kept for someone else'), findsOneWidget);
    expect(find.textContaining('Nobody is waiting'), findsNothing);
  });
}
