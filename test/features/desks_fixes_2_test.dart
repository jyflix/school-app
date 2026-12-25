import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/desks/passes.dart';

import '../support/clock.dart';
import '../support/harness.dart';

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await settle(tester, 300);
  await tester.tap(finder.first);
  await settle(tester, 900);
}

GatePass _pass(School s, DateTime at) => s.frontDesk.createPass(
  studentId: Cast.leo,
  createdBy: Cast.anita,
  pickupBy: 'Rosa Fernandes',
  relation: 'Aunt',
  pickupAt: at,
  reason: 'Dentist.',
);

void main() {
  setUpAll(loadAppFonts);

  group('a pass that has been checked', () {
    late School s;
    late void Function(Duration) advance;
    late GatePass pass;

    Future<void> check(WidgetTester tester) async {
      (s, advance) = tickingSchool();
      pass = _pass(s, tuesday.add(const Duration(minutes: 6)));
      useScreen(tester, Screens.phone);
      await pumpPage(
        tester,
        s,
        appPages.build(Feature.passes),
        role: Role.frontDesk,
      );
      await settle(tester);
      for (final digit in pass.code.split('')) {
        await tester.tap(find.text(digit).last);
        await tester.pump(const Duration(milliseconds: 120));
      }
      await settle(tester);
      expect(find.byType(SlideAction), findsOneWidget);
    }

    testWidgets('lets nobody go once it is cancelled', (tester) async {
      await check(tester);
      s.frontDesk.cancelPass(pass.id);
      await settle(tester);
      expect(find.byType(SlideAction), findsNothing);
      expect(
        find.text('That pass was cancelled. Call home before anyone leaves.'),
        findsOneWidget,
      );
      await shot(tester, 'pass-called-off');
      await _tap(tester, find.text('Check another pass'));
      expect(find.textContaining('six digits'), findsOneWidget);
    });

    testWidgets('lets nobody go when the thumb was already on its way', (
      tester,
    ) async {
      await check(tester);
      final slider = find.byType(SlideAction);
      final box = tester.getRect(slider);
      final thumb = await tester.startGesture(
        box.centerLeft + const Offset(24, 0),
      );
      await thumb.moveBy(const Offset(80, 0));
      await tester.pump(const Duration(milliseconds: 60));
      s.frontDesk.cancelPass(pass.id);
      await tester.pump(const Duration(milliseconds: 30));
      await thumb.moveBy(Offset(box.width, 0));
      await tester.pump(const Duration(milliseconds: 30));
      await thumb.up();
      await settle(tester);
      expect(s.frontDesk.pass(pass.id)!.state, PassState.cancelled);
      expect(find.textContaining('has left with'), findsNothing);
      expect(find.textContaining('Call home'), findsOneWidget);
    });

    testWidgets('lets nobody go the next day', (tester) async {
      await check(tester);
      advance(const Duration(days: 1));
      s.clock.wake();
      await settle(tester);
      expect(find.byType(SlideAction), findsNothing);
      expect(find.textContaining('not for today'), findsOneWidget);
    });
  });

  testWidgets('a pass nobody used says so the day after', (tester) async {
    final (s, advance) = tickingSchool();
    final pass = _pass(s, tuesday.add(const Duration(hours: 1)));
    advance(const Duration(days: 1));
    useScreen(tester, const Size(390, 1600));
    await pumpPage(
      tester,
      s,
      const PassesPage(list: true),
      role: Role.frontDesk,
    );
    await settle(tester);
    final row = find.ancestor(
      of: find.text('Leo Fernandes'),
      matching: find.byType(PassRow),
    );
    expect(
      find.descendant(of: row.first, matching: find.text('Not used')),
      findsOneWidget,
    );
    await shot(tester, 'pass-list-not-used');
    await pumpPage(tester, s, appPages.build(Feature.passes, pass.id));
    await settle(tester);
    expect(
      find.text('Nobody used this pass. The code no longer works.'),
      findsOneWidget,
    );
    expect(find.textContaining('The front desk checks'), findsNothing);
    await shot(tester, 'pass-not-used');
  });

  testWidgets('a late book taken back by mistake goes back out', (
    tester,
  ) async {
    final s = demoSchool();
    final late = s.library.overdue.first;
    final fine = s.library.fineFor(late);
    useScreen(tester, Screens.phone);
    await pumpPage(
      tester,
      s,
      appPages.build(Feature.overdue),
      role: Role.librarian,
    );
    await settle(tester);
    await _tap(tester, find.text(s.library.book(late.bookId).title));
    await _tap(tester, find.text('Take back'));
    await _tap(tester, find.text('Fine paid, take it back'));
    expect(s.library.loan(late.id)!.isOut, isFalse);
    await shot(tester, 'take-back-done');
    await _tap(tester, find.text('Undo'));
    expect(s.library.loan(late.id)!.isOut, isTrue);
    expect(s.library.fineFor(s.library.loan(late.id)!), fine);
    expect(find.text('Fine paid, take it back'), findsOneWidget);
    expect(find.text('BACK'), findsNothing);
    await shot(tester, 'take-back-undone');
  });

  group('a new book with a slip in it', () {
    late School s;

    Future<void> add(WidgetTester tester) async {
      s = demoSchool();
      useScreen(tester, Screens.phone);
      await pumpPage(
        tester,
        s,
        appPages.build(Feature.books),
        role: Role.librarian,
      );
      await settle(tester);
      await _tap(tester, find.text('Add a book'));
      for (final (label, text) in [
        ('Title', 'Tresure Island'),
        ('Author', 'Robert Louis Stevenson'),
        ('Year', '1883'),
        ('Pages', '292'),
      ]) {
        final field = find.widgetWithText(AppField, label);
        await tester.ensureVisible(field);
        await tester.enterText(field, text);
        await tester.pump();
      }
      await _tap(tester, find.text('Put it on the shelf'));
      await settle(tester, 1800);
      expect(s.library.search('Tresure'), hasLength(1));
    }

    testWidgets('comes off the shelf again from the toast', (tester) async {
      await add(tester);
      await shot(tester, 'book-added');
      await tester.tap(find.text('Undo'));
      await settle(tester, 1200);
      expect(s.library.search('Tresure'), isEmpty);
      expect(find.bySemanticsLabel(RegExp('^Tresure')), findsNothing);
    });

    testWidgets('is put right in the form it was written in', (tester) async {
      await add(tester);
      await settle(tester, 6000);
      await _tap(tester, find.bySemanticsLabel(RegExp('^Tresure Island')));
      await settle(tester, 900);
      await _tap(tester, find.text('Change'));
      final title = find.widgetWithText(AppField, 'Tresure Island');
      await tester.ensureVisible(title);
      await tester.enterText(title, 'Treasure Island');
      await shot(tester, 'book-change');
      await _tap(tester, find.text('Save changes'));
      expect(find.text('Treasure Island'), findsWidgets);
      expect(s.library.search('Tresure'), isEmpty);
      await shot(tester, 'book-changed');
      // The shelf behind it has the new title too.
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await settle(tester, 1500);
      expect(find.bySemanticsLabel(RegExp('^Tresure')), findsNothing);
    });
  });

  testWidgets('a badge hung back up does not push the others aside at once', (
    tester,
  ) async {
    final s = demoSchool();
    useScreen(tester, Screens.phone);
    await pumpPage(
      tester,
      s,
      appPages.build(Feature.visitors),
      role: Role.frontDesk,
    );
    await settle(tester);
    final [first, second, ...] = s.frontDesk.inside;
    double left(Visitor v) => tester
        .getTopLeft(find.bySemanticsLabel(RegExp('^${v.name}, badge')).first)
        .dx;
    final (home, beside) = (left(first), left(second));
    s.frontDesk.signOut(first.id);
    await settle(tester, 1500);
    expect(left(second), closeTo(home, 1));

    s.frontDesk.undoSignOut(first.id);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(left(second), closeTo(home, 40));
    await settle(tester, 2500);
    expect(left(first), closeTo(home, 1));
    expect(left(second), closeTo(beside, 1));
  });

  group('a phone left open overnight', () {
    final evening = DateTime(2026, 3, 17, 15, 50);
    final morning = DateTime(2026, 3, 18, 6, 50);

    testWidgets('counts the days a book is late', (tester) async {
      await expectToFollowTheClock(
        tester,
        tickingSchool(evening),
        Feature.overdue,
        who: Cast.duarte,
        until: morning,
      );
    });

    testWidgets('shows when a book is due on its page', (tester) async {
      final ticking = tickingSchool(evening);
      await expectToFollowTheClock(
        tester,
        ticking,
        Feature.books,
        arg: ticking.$1.library.loansOf(Cast.maya).first.bookId,
        who: Cast.duarte,
        until: morning,
      );
    });

    for (final who in [Cast.mbeki, Cast.cho]) {
      testWidgets('shows a pass of yesterday as such, $who', (tester) async {
        final ticking = tickingSchool(evening);
        await expectToFollowTheClock(
          tester,
          ticking,
          Feature.passes,
          arg: _pass(ticking.$1, evening).id,
          who: who,
          until: morning,
        );
      });
    }
  });
}
