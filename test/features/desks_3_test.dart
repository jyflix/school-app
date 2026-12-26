import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/desks/badge.dart';
import 'package:school_app/features/desks/pass_code.dart';

import '../support/harness.dart';

/// Signs in as [role] and shows [page].
Future<void> _as(
  WidgetTester tester,
  School school,
  Role role,
  Widget page, {
  Size size = Screens.phone,
}) async {
  useScreen(tester, size);
  school.session.signInAs(Cast.demoFor[role]!);
  await tester.pumpWidget(const SizedBox());
  await pumpPage(tester, school, page, role: role);
  await settle(tester);
}

Future<void> _tap(WidgetTester tester, Finder finder, [int ms = 1600]) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await settle(tester, ms);
}

/// Fills in the sign-in form, up to its button.
Future<void> _arrive(WidgetTester tester, String name) async {
  await _tap(tester, find.text('Sign in a visitor'));
  await tester.enterText(find.widgetWithText(AppField, 'Name'), name);
  await _tap(tester, find.text('Choose a member of staff'));
  await tester.enterText(find.byType(EditableText).last, 'whit');
  await settle(tester, 400);
  await _tap(tester, find.text('Mr Whitlock').last);
  await _tap(tester, find.text('Repair'));
  await tester.enterText(
    find.widgetWithText(AppField, 'Phone'),
    '303 555 0144',
  );
  await settle(tester, 400);
}

/// Types a code on the keypad, the way a thumb would.
Future<void> _code(WidgetTester tester, String code) async {
  for (final digit in code.split('')) {
    await tester.tap(
      find.descendant(of: find.byType(Keypad), matching: find.text(digit)),
    );
    await tester.pump(const Duration(milliseconds: 120));
  }
  await settle(tester);
}

Student _student(School s, String name) =>
    s.directory.students.firstWhere((x) => x.name == name);

/// Picks someone in the sheet that asks who has just come in.
Future<void> _whoIsLate(WidgetTester tester, String name) async {
  await _tap(tester, find.text('Log a late arrival'));
  await tester.enterText(find.byType(EditableText).last, name.toLowerCase());
  await settle(tester, 400);
  await _tap(tester, find.text(name).last);
}

void main() {
  setUpAll(loadAppFonts);

  group('visitors', () {
    testWidgets('sign in, get a badge, and sign out', (tester) async {
      final s = demoSchool();
      await _as(tester, s, Role.frontDesk, appPages.build(Feature.visitors));
      await _arrive(tester, 'Nils Berg');
      await shot(tester, 'sign-in-filled');
      await tester.tap(find.text('Sign in and print a badge'));
      await settle(tester, 5000);

      // Back on the page, with the new badge first on the rail.
      expect(find.text('Sign in and print a badge'), findsNothing);
      final nils = s.frontDesk.inside.first;
      expect(nils.name, 'Nils Berg');
      expect(nils.badge, 3);
      expect(nils.purpose, 'Repair');
      expect(find.text('3'), findsWidgets);
      final badges = tester.widgetList<VisitorBadge>(find.byType(VisitorBadge));
      expect(badges.first.visitor.id, nils.id);
      expect(find.text('Just arrived'), findsOneWidget);
      // Whoever they came to see knows.
      expect(
        s.inbox.forPerson(nils.hostId).first.title,
        'Nils Berg is here to see you',
      );

      await _tap(tester, find.text('Sign out').first);
      expect(s.frontDesk.inside.any((v) => v.id == nils.id), isFalse);
      expect(find.byType(VisitorBadge), findsNWidgets(2));
      expect(find.text('Nils Berg signed out'), findsOneWidget);
      await _tap(tester, find.text('Undo'));
      expect(s.frontDesk.inside.first.id, nils.id);
      expect(find.byType(VisitorBadge), findsNWidgets(3));
      expect(tester.takeException(), isNull);
    });

    testWidgets('cannot be signed in with half the form', (tester) async {
      final s = demoSchool();
      await _as(tester, s, Role.admin, appPages.build(Feature.visitors));
      await _tap(tester, find.text('Sign in a visitor'));
      await _tap(tester, find.text('Sign in and print a badge'));
      expect(find.text('Type their name'), findsOneWidget);
      expect(find.text('Choose who they are here for'), findsOneWidget);
      expect(s.frontDesk.inside, hasLength(2));
      await tester.enterText(find.widgetWithText(AppField, 'Phone'), '303');
      await settle(tester, 400);
      expect(find.textContaining('at least 7 digits'), findsOneWidget);
      await shot(tester, 'sign-in-refused');
    });

    testWidgets('who came before need no retyping', (tester) async {
      final s = demoSchool();
      await _as(tester, s, Role.frontDesk, appPages.build(Feature.visitors));
      await _tap(tester, find.text('Greta Ruiz'));
      await shot(tester, 'visitor-sheet');
      await _tap(tester, find.text('Sign in again'));
      await _tap(tester, find.text('Sign in and print a badge'), 5000);
      expect(s.frontDesk.inside.first.name, 'Greta Ruiz');
      expect(s.frontDesk.inside, hasLength(3));
    });

    testWidgets('can be called from their details', (tester) async {
      final dialled = <String>[];
      const phone = MethodChannel('plugins.flutter.io/url_launcher');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(phone, (call) async {
        if (call.method == 'launch') {
          dialled.add((call.arguments as Map)['url'] as String);
        }
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(phone, null));
      final s = demoSchool();
      await _as(tester, s, Role.frontDesk, appPages.build(Feature.visitors));
      await _tap(tester, find.text('Greta Ruiz'));
      await _tap(tester, find.text('Call Greta Ruiz'));
      final greta = s.frontDesk.visitors.firstWhere(
        (v) => v.name == 'Greta Ruiz',
      );
      final digits = greta.phone.replaceAll(RegExp('[^0-9+]'), '');
      expect(dialled, ['tel:$digits']);
    });

    testWidgets('leave empty clips behind', (tester) async {
      final s = demoSchool();
      await _as(tester, s, Role.frontDesk, appPages.build(Feature.visitors));
      for (final v in [...s.frontDesk.inside]) {
        s.frontDesk.signOut(v.id);
        await settle(tester, 1200);
      }
      expect(find.byType(VisitorBadge), findsNothing);
      expect(find.byType(BadgeClip), findsWidgets);
      expect(find.text('inside. Nobody is visiting.'), findsOneWidget);
      await shot(tester, 'visitors-empty');
    });
  });

  group('gate passes', () {
    testWidgets('a wrong code is refused and cleared', (tester) async {
      final s = demoSchool();
      await _as(tester, s, Role.frontDesk, appPages.build(Feature.passes));
      await _code(tester, '111155');
      expect(find.textContaining('No pass has that code.'), findsOneWidget);
      expect(find.byType(SlideAction), findsNothing);
      // One that was used yesterday says so, rather than just no.
      await _code(tester, '730264');
      expect(find.textContaining('was already used yesterday'), findsOneWidget);
      // A cancelled one asks the desk to call home.
      s.frontDesk.cancelPass('pass-1');
      await _code(tester, '482915');
      expect(find.textContaining('That pass was cancelled.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the right code lets them go', (tester) async {
      final s = demoSchool();
      await _as(tester, s, Role.frontDesk, appPages.build(Feature.passes));
      await _code(tester, '482915');
      expect(find.text('Daniyar Ahmed'), findsOneWidget);
      expect(find.text('Joan Ahmed, aunt'), findsOneWidget);
      expect(find.text('Is this Joan Ahmed?'), findsOneWidget);
      expect(s.frontDesk.pass('pass-1')!.state, PassState.active);

      await tester.drag(find.byType(SlideAction), const Offset(330, 0));
      await settle(tester);
      expect(s.frontDesk.pass('pass-1')!.state, PassState.used);
      expect(find.widgetWithText(Stamp, 'RELEASED'), findsOneWidget);
      expect(find.text('Daniyar has left with Joan Ahmed'), findsOneWidget);
      final clara = s.frontDesk.pass('pass-1')!.createdBy;
      expect(s.inbox.forPerson(clara).first.title, 'Daniyar has left school');

      // The same code does not work twice.
      await _tap(tester, find.text('Check another pass'));
      await _code(tester, '482915');
      expect(find.textContaining('was already used today'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a short screen shows that the family has been told', (
      tester,
    ) async {
      final s = demoSchool();
      await _as(
        tester,
        s,
        Role.frontDesk,
        appPages.build(Feature.passes),
        size: const Size(360, 700),
      );
      await _code(tester, '482915');
      await tester.drag(find.byType(SlideAction), const Offset(330, 0));
      await settle(tester);
      expect(
        tester
            .getRect(find.text("Daniyar's family has a notification."))
            .bottom,
        lessThan(
          tester
                  .getRect(find.widgetWithText(AppButton, 'Check another pass'))
                  .top -
              12,
        ),
      );
    });

    for (final (size, scale) in [
      (Screens.phone, 1.0),
      (const Size(360, 640), 1.0),
      (const Size(320, 568), 1.6),
    ]) {
      testWidgets('every key and the code fit a '
          '${size.width.round()} by ${size.height.round()} screen', (
        tester,
      ) async {
        useScreen(tester, size);
        final s = demoSchool();
        for (final arg in [null, 'pass-1']) {
          await pumpPage(
            tester,
            s,
            KeyedSubtree(
              key: ValueKey(arg),
              child: appPages.build(Feature.passes, arg),
            ),
            role: Role.frontDesk,
            textScale: scale,
          );
          await settle(tester);
          final keys = tester.getRect(find.byType(Keypad));
          expect(keys.bottom, lessThanOrEqualTo(size.height));
          await _code(tester, '40');
          // The digits stand above the keys, not behind them.
          final places = tester.getRect(find.byType(CodePlaces));
          expect(places.bottom, lessThan(keys.top));
          expect(places.top, greaterThan(56));
          await shot(tester, 'keys-${size.height.round()}-$arg');
        }
      });
    }

    testWidgets('only the code on this pass opens its page', (tester) async {
      final s = demoSchool();
      final other = s.frontDesk.createPass(
        studentId: Cast.leo,
        createdBy: Cast.anita,
        pickupBy: 'Rosa Fernandes',
        relation: 'Grandmother',
        pickupAt: DateTime(2026, 3, 17, 12),
        reason: 'Family lunch',
      );
      await _as(
        tester,
        s,
        Role.frontDesk,
        appPages.build(Feature.passes, 'pass-1'),
      );
      await _code(tester, other.code);
      expect(
        find.textContaining('That code is for Leo Fernandes'),
        findsOneWidget,
      );
      await _code(tester, '482915');
      expect(find.byType(SlideAction), findsOneWidget);
    });

    testWidgets('the list shows who is expected and who has gone', (
      tester,
    ) async {
      final s = demoSchool();
      await _as(tester, s, Role.frontDesk, appPages.build(Feature.passes));
      await _code(tester, '48');
      await _tap(tester, find.text('1 expected'));
      expect(find.text('Leaving today'), findsOneWidget);
      expect(find.text('in 1 h 6 min'), findsOneWidget);
      expect(find.text('Nia Oliveira'), findsOneWidget);
      // Half a code is still there on the way back.
      await _tap(tester, find.text('Check a pass'));
      expect(find.text('4').hitTestable(), findsNWidgets(2));
      await _tap(tester, find.text('1 expected'));
      await _tap(tester, find.text('Daniyar Ahmed'));
      expect(find.text('Made by'), findsOneWidget);
    });
  });

  group('late arrivals', () {
    testWidgets('are logged, and the register follows', (tester) async {
      final s = demoSchool();
      final selma = _student(s, 'Selma Lopez');
      for (final day in [10, 11, 12]) {
        final date = DateTime(2026, 3, day);
        s.attendance.correct(
          classId: selma.classId,
          date: date,
          by: Cast.okafor,
          marks: {
            ...s.attendance.register(selma.classId, date)!.marks,
            selma.id: AttendanceMark.late,
          },
        );
      }
      expect(
        s.attendance.markFor(selma.id, tuesday),
        isNot(AttendanceMark.late),
      );
      final logged = s.frontDesk.latesOn(tuesday).length;
      await _as(tester, s, Role.frontDesk, appPages.build(Feature.lateLog));
      await _whoIsLate(tester, 'Selma Lopez');
      expect(find.text('2 h 24 min after the first bell'), findsOneWidget);
      // Often late this month: worth a kind word.
      expect(find.textContaining('everything is all right'), findsOneWidget);

      // It needs a reason first.
      await _tap(tester, find.text('Log Selma as late'));
      expect(find.text('Choose a reason first.'), findsOneWidget);
      expect(s.frontDesk.latesOn(tuesday), hasLength(logged));
      await _tap(tester, find.text('Traffic').last);
      await _tap(tester, find.text('Log Selma as late'));

      final entry = s.frontDesk.latesOn(tuesday).first;
      expect(entry.studentId, selma.id);
      expect(entry.reason, 'Traffic');
      expect(entry.at, tuesday);
      expect(s.attendance.markFor(selma.id, tuesday), AttendanceMark.late);
      expect(find.text('${logged + 1}'), findsWidgets);
      expect(find.text('Late on the register'), findsNWidgets(logged + 1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('are not logged twice on one day', (tester) async {
      final s = demoSchool();
      await _as(tester, s, Role.admin, appPages.build(Feature.lateLog));
      await _whoIsLate(tester, 'Aiko Ramos');
      expect(
        find.text('Aiko was already logged at 9:02 am today.'),
        findsOneWidget,
      );
      expect(find.text('Log Aiko as late'), findsNothing);
      await _tap(tester, find.text('Close'));
      expect(s.frontDesk.latesOn(tuesday), hasLength(3));
    });

    testWidgets('take a reason in your own words', (tester) async {
      final s = demoSchool();
      await _as(tester, s, Role.frontDesk, appPages.build(Feature.lateLog));
      await _whoIsLate(tester, 'Leo Fernandes');
      await _tap(tester, find.text('Something else'));
      await _tap(tester, find.text('Log Leo as late'));
      expect(find.text('Write a few words'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(AppField, 'What happened'),
        'The road was flooded',
      );
      await settle(tester, 400);
      await _tap(tester, find.text('Log Leo as late'));
      expect(s.frontDesk.latesOn(tuesday).first.reason, 'The road was flooded');
    });

    testWidgets('before the first bell there is nothing to log', (
      tester,
    ) async {
      final s = demoSchool(DateTime(2026, 3, 17, 7, 40));
      await _as(tester, s, Role.frontDesk, appPages.build(Feature.lateLog));
      expect(
        find.text('The first bell is at 8:00 am. Nobody is late yet.'),
        findsOneWidget,
      );
      expect(find.text('Log a late arrival'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('the front desk sees the day change', (tester) async {
    final s = demoSchool();
    await _as(
      tester,
      s,
      Role.frontDesk,
      appPages.build(Feature.today),
      size: const Size(390, 1200),
    );
    expect(find.text('visitors inside'), findsOneWidget);
    expect(find.text('last 9:02 am'), findsOneWidget);
    await _arrive(tester, 'Nils Berg');
    await tester.tap(find.text('Sign in and print a badge'));
    await settle(tester, 5000);
    expect(find.byType(VisitorBadge), findsNWidgets(3));
    s.frontDesk.logLate(Cast.maya, 'Traffic');
    await settle(tester);
    expect(find.text('last 10:24 am'), findsOneWidget);
    await _tap(tester, find.text('Daniyar Ahmed'));
    expect(find.text('Made by'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
