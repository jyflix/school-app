import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';

Widget _page(Feature feature, [String? arg]) => appPages.build(feature, arg);

/// Taps something after scrolling it into view.
Future<void> _tap(WidgetTester tester, Finder what, {int wait = 700}) async {
  await tester.ensureVisible(what);
  await settle(tester, 300);
  await tester.tap(what);
  await settle(tester, wait);
}

/// Takes a picture at each of these moments, in milliseconds from now.
Future<void> _frames(WidgetTester tester, String name, List<int> at) async {
  var passed = 0;
  for (final ms in at) {
    // Small steps, so that springs and queued animations keep their shape.
    while (passed < ms) {
      final step = ms - passed < 50 ? ms - passed : 50;
      await tester.pump(Duration(milliseconds: step));
      passed += step;
    }
    await shot(tester, '$name-${ms.toString().padLeft(4, '0')}');
  }
}

GatePass _pass(School school, {DateTime? at, String student = Cast.maya}) =>
    school.frontDesk.createPass(
      studentId: student,
      createdBy: Cast.anita,
      pickupBy: 'Anita Fernandes',
      relation: 'Mother',
      pickupAt: at ?? DateTime(2026, 3, 17, 11, 40),
      reason: 'Dentist',
    );

void main() {
  setUpAll(loadAppFonts);

  group('gate passes', () {
    testWidgets('a parent makes one and the ticket is printed', (tester) async {
      useScreen(tester, Screens.phone);
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        _page(Feature.gatePass),
        role: Role.parent,
      );
      await settle(tester);
      expect(find.text('No passes right now'), findsOneWidget);

      await _tap(tester, find.text('Make a gate pass'), wait: 1500);
      // The next bell is offered, so most people only say why.
      expect(find.text('10:55 am'), findsOneWidget);
      expect(
        find.text('Misses English, PE, Spanish and Music'),
        findsOneWidget,
      );

      // Without a reason it is not made, and it says what is missing.
      await _tap(tester, find.text('Make a pass for Maya'));
      expect(find.text('Say why, so the class teacher knows.'), findsOneWidget);
      expect(school.frontDesk.passes(createdBy: Cast.anita), isEmpty);

      await _tap(tester, find.text('Dentist'));
      expect(find.text('Say why, so the class teacher knows.'), findsNothing);
      await tester.tap(find.text('Make a pass for Maya'));
      await tester.pump();
      await _frames(tester, 'print', [300, 500, 700, 900, 1150, 1900]);

      final pass = school.frontDesk.passes(createdBy: Cast.anita).single;
      expect(pass.studentId, Cast.maya);
      expect(pass.pickupBy, 'Anita Fernandes');
      expect(pass.relation, 'Mother');
      expect(pass.pickupAt, DateTime(2026, 3, 17, 10, 55));
      expect(pass.reason, 'Dentist');
      final code = '${pass.code.substring(0, 3)} ${pass.code.substring(3)}';
      expect(find.text(code), findsOneWidget);
      expect(find.text('No passes right now'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('someone else needs a name and how they know the child', (
      tester,
    ) async {
      useScreen(tester, const Size(390, 1400));
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        _page(Feature.gatePass),
        role: Role.parent,
      );
      await settle(tester);
      await _tap(tester, find.text('Make a gate pass'), wait: 1500);
      await _tap(tester, find.text('Leo'));
      await _tap(tester, find.text('Family plans'));
      await _tap(tester, find.text('Someone else'));
      await _tap(tester, find.text('Make a pass for Leo'));
      expect(
        find.text('Write their name, so the front desk can check.'),
        findsOneWidget,
      );
      expect(find.text('Choose how they know Leo.'), findsOneWidget);
      expect(school.frontDesk.passes(createdBy: Cast.anita), isEmpty);
      await shot(tester, 'pass-someone-else');

      await tester.enterText(
        find.widgetWithText(TextField, 'As it is on their ID'),
        'Rosa Fernandes',
      );
      await _tap(tester, find.text('Grandparent'));
      // Thursday, at lunch.
      await _tap(tester, find.text('19'));
      expect(find.text('11:40 am'), findsOneWidget);
      await _tap(tester, roundButton('Five minutes later'));
      expect(find.text('11:45 am'), findsOneWidget);
      await _tap(tester, find.text('Make a pass for Leo'), wait: 2000);

      final pass = school.frontDesk.passes(createdBy: Cast.anita).single;
      expect(pass.studentId, Cast.leo);
      expect(pass.pickupBy, 'Rosa Fernandes');
      expect(pass.relation, 'Grandparent');
      expect(pass.pickupAt, DateTime(2026, 3, 19, 11, 45));
      expect(find.textContaining('Rosa Fernandes'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('refuses a time that has gone, or outside school hours', (
      tester,
    ) async {
      useScreen(tester, const Size(390, 1300));
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        _page(Feature.gatePass),
        role: Role.parent,
      );
      await settle(tester);
      await _tap(tester, find.text('Make a gate pass'), wait: 1500);
      await _tap(tester, find.text('Doctor'));

      Future<void> type(String hour, String minute, String half) async {
        await _tap(tester, find.textContaining(RegExp(r'^\d+:\d\d [ap]m$')));
        await _tap(tester, find.byIcon(Icons.keyboard_outlined));
        final fields = find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(TextField),
        );
        await tester.enterText(fields.at(0), hour);
        await tester.enterText(fields.at(1), minute);
        await _tap(tester, find.text(half));
        await _tap(tester, find.text('OK'));
      }

      await type('9', '30', 'AM');
      expect(
        find.text('That time has passed. It is 10:24 am now.'),
        findsOneWidget,
      );
      await _tap(tester, find.text('Make a pass for Maya'));
      expect(school.frontDesk.passes(createdBy: Cast.anita), isEmpty);
      await shot(tester, 'pass-too-early');

      await type('5', '15', 'PM');
      expect(
        find.text(
          'School runs from 8:00 am to 2:40 pm. Pick a time in between.',
        ),
        findsOneWidget,
      );
      await _tap(tester, find.text('Make a pass for Maya'));
      expect(school.frontDesk.passes(createdBy: Cast.anita), isEmpty);

      // One step back brings it inside the day again.
      await _tap(tester, roundButton('Five minutes earlier'));
      expect(find.text('2:40 pm'), findsOneWidget);
      await _tap(tester, find.text('Make a pass for Maya'), wait: 1800);
      expect(
        school.frontDesk.passes(createdBy: Cast.anita).single.pickupAt,
        DateTime(2026, 3, 17, 14, 40),
      );
    });

    testWidgets('one pass a day for each child', (tester) async {
      useScreen(tester, const Size(390, 1300));
      final school = demoSchool();
      _pass(school);
      await pumpPage(
        tester,
        school,
        _page(Feature.gatePass),
        role: Role.parent,
      );
      await settle(tester);
      await _tap(tester, find.text('Make a gate pass'), wait: 1500);
      expect(find.textContaining('Maya already has a pass'), findsOneWidget);
      await _tap(tester, find.text('Doctor'));
      await _tap(tester, find.text('Make a pass for Maya'));
      expect(school.frontDesk.passes(createdBy: Cast.anita), hasLength(1));
      // Another day is fine.
      await _tap(tester, find.text('18'));
      expect(find.textContaining('Maya already has a pass'), findsNothing);
      await _tap(tester, find.text('Make a pass for Maya'), wait: 1800);
      expect(school.frontDesk.passes(createdBy: Cast.anita), hasLength(2));
    });

    testWidgets('the stub tears off when the front desk uses it', (
      tester,
    ) async {
      useScreen(tester, Screens.phone);
      final school = demoSchool();
      final pass = _pass(school);
      await pumpPage(
        tester,
        school,
        _page(Feature.gatePass),
        role: Role.parent,
      );
      await settle(tester);
      expect(find.byType(CodeView), findsOneWidget);
      expect(find.text('COLLECTED'), findsNothing);
      await shot(tester, 'tear-0000');

      school.frontDesk.release(pass.id);
      await tester.pump();
      await _frames(tester, 'tear', [
        150,
        400,
        650,
        850,
        1000,
        1150,
        1400,
        2100,
      ]);
      expect(find.text('COLLECTED'), findsOneWidget);
      expect(find.byType(CodeView), findsNothing);
      expect(
        find.text('Anita Fernandes collected Maya at 10:24 am.'),
        findsOneWidget,
      );
      expect(find.text('Cancel pass'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('cancelling asks first, then strikes the ticket through', (
      tester,
    ) async {
      useScreen(tester, Screens.phone);
      final school = demoSchool();
      final pass = _pass(school);
      await pumpPage(
        tester,
        school,
        _page(Feature.gatePass),
        role: Role.parent,
      );
      await settle(tester);

      await _tap(tester, find.text('Cancel pass'));
      expect(find.text('Cancel this pass?'), findsOneWidget);
      await _tap(tester, find.text('Keep it'));
      expect(school.frontDesk.pass(pass.id)!.state, PassState.active);

      await _tap(tester, find.text('Cancel pass'));
      await tester.tap(find.text('Cancel pass').last);
      await tester.pump();
      await _frames(tester, 'strike', [250, 500, 700, 900, 1400]);
      expect(school.frontDesk.pass(pass.id)!.state, PassState.cancelled);
      expect(school.frontDesk.verify(pass.code), isNull);
      expect(find.text('Cancelled. The code no longer works.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the code fills the screen, and shows when it is used', (
      tester,
    ) async {
      useScreen(tester, Screens.phone);
      final school = demoSchool();
      final pass = _pass(school);
      await pumpPage(
        tester,
        school,
        _page(Feature.gatePass),
        role: Role.parent,
        brightness: Brightness.dark,
      );
      await settle(tester);
      await shot(tester, 'pass-dark');
      await _tap(tester, find.text('Show it big'), wait: 1000);
      await shot(tester, 'big-code');
      expect(find.text('COLLECTED'), findsNothing);
      school.frontDesk.release(pass.id);
      await settle(tester, 1200);
      expect(find.text('COLLECTED'), findsOneWidget);
      await shot(tester, 'big-code-used');
      await _tap(tester, roundButton('Close'));
      expect(find.text('Leave early'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a student sees their own pass and cannot make one', (
      tester,
    ) async {
      useScreen(tester, Screens.phone);
      final school = demoSchool();
      _pass(school);
      await pumpPage(tester, school, _page(Feature.gatePass));
      await settle(tester);
      expect(
        find.text('Meet Anita Fernandes at the front desk.'),
        findsOneWidget,
      );
      expect(find.text('Make a gate pass'), findsNothing);
      expect(find.text('Cancel pass'), findsNothing);
      await shot(tester, 'pass-student');
    });

    testWidgets('a link opens the pass it names, and only your own', (
      tester,
    ) async {
      useScreen(tester, Screens.phone);
      final school = demoSchool();
      final pass = _pass(school);
      school.frontDesk.release(pass.id);
      await pumpPage(
        tester,
        school,
        _page(Feature.gatePass, pass.id),
        role: Role.parent,
      );
      // It had already been used, so the tear plays once for whoever missed it.
      expect(find.byType(CodeView), findsOneWidget);
      await settle(tester, 4500);
      expect(find.text('COLLECTED'), findsOneWidget);
      expect(find.byType(CodeView), findsNothing);
    });

    for (final id in ['pass-1', 'nothing-here']) {
      testWidgets('a link to $id says the pass is gone', (tester) async {
        useScreen(tester, Screens.phone);
        await pumpPage(
          tester,
          demoSchool(),
          _page(Feature.gatePass, id),
          role: Role.parent,
        );
        await settle(tester);
        expect(find.text('That pass is gone'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
