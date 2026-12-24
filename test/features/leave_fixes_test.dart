import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/family/leave_form.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<void> show(
    WidgetTester tester,
    School s,
    Widget page, {
    required Role role,
    String? as,
    Size size = Screens.phone,
    double textScale = 1,
    Brightness brightness = Brightness.light,
    bool calm = false,
  }) async {
    final id = as ?? Cast.demoFor[role]!;
    if (!s.session.isSignedIn || s.session.me.id != id) s.session.signInAs(id);
    useScreen(tester, size);
    await tester.pumpWidget(const SizedBox());
    await pumpPage(
      tester,
      s,
      page,
      role: role,
      textScale: textScale,
      brightness: brightness,
      calm: calm,
    );
    await settle(tester, 2600);
    expect(tester.takeException(), isNull);
  }

  Future<void> look(
    WidgetTester tester,
    School s,
    String name,
    Widget page, {
    required Role role,
  }) async {
    for (final (tag, size, scale, brightness) in [
      ('light', Screens.phone, 1.0, Brightness.light),
      ('dark', Screens.phone, 1.0, Brightness.dark),
      ('small', Screens.small, 1.6, Brightness.light),
    ]) {
      await show(
        tester,
        s,
        page,
        role: role,
        size: size,
        textScale: scale,
        brightness: brightness,
      );
      await shot(tester, '$name-$tag');
    }
  }

  LeaveRequest ask(School s, String person, String by, DateTime day) {
    s.leave.apply(
      personId: person,
      requestedBy: by,
      kind: LeaveKind.sick,
      from: day,
      to: day,
      reason: 'Fever since last night',
    );
    return s.leave.madeBy(by).first;
  }

  Widget page(Feature feature, [String? arg]) => appPages.build(feature, arg);
  int waiting(School s) => s.leave.pendingFor(Cast.okafor).length;

  group('approving', () {
    for (final calm in [false, true]) {
      testWidgets('takes one letter for a double tap${calm ? ', calm' : ''}', (
        tester,
      ) async {
        for (final gap in [40, 140, 300, 450, 600]) {
          final s = demoSchool();
          expect(waiting(s), 2);
          await show(
            tester,
            s,
            page(Feature.approvals),
            role: Role.teacher,
            calm: calm,
          );
          await tester.tap(find.text('Approve'));
          for (var ms = 0; ms < gap; ms += 20) {
            await tester.pump(const Duration(milliseconds: 20));
          }
          await tester.tap(find.text('Approve'), warnIfMissed: false);
          await settle(tester, 1500);
          expect(waiting(s), 1, reason: '$gap ms');
          // Once the next letter is up, it can be answered.
          await tester.tap(find.text('Approve'));
          await settle(tester, 1500);
          expect(waiting(s), 0, reason: '$gap ms');
        }
      });
    }

    testWidgets('does not change what the letter says as it goes', (
      tester,
    ) async {
      final s = demoSchool();
      await show(tester, s, page(Feature.approvals), role: Role.admin);
      expect(find.textContaining('will need cover'), findsWidgets);
      await tester.tap(find.text('Approve'));
      for (var i = 0; i < 24; i++) {
        await tester.pump(const Duration(milliseconds: 40));
        expect(find.text('No lessons to cover'), findsNothing);
        if (i.isEven) await shot(tester, 'approve-$i');
      }
      expect(tester.takeException(), isNull);
      await settle(tester, 1500);
    });

    testWidgets('says that a mark will change', (tester) async {
      final s = demoSchool();
      final r = ask(s, Cast.leo, Cast.anita, tuesday);
      await show(
        tester,
        s,
        page(Feature.approvals, r.id),
        role: Role.teacher,
        as: Cast.diallo,
      );
      expect(
        find.text(
          'In school today. Saying yes changes the register to excused.',
        ),
        findsOneWidget,
      );
      await shot(tester, 'approval-here');
      await tester.tap(find.text('Approve'));
      await settle(tester, 2000);
      await show(tester, s, page(Feature.leave, r.id), role: Role.parent);
      expect(
        find.text('Leo is marked as excused for that day.'),
        findsOneWidget,
      );
      s.session.pickChild(Cast.leo);
      await show(tester, s, page(Feature.today), role: Role.parent);
      expect(find.text('Away today'), findsWidgets);
    });
  });

  testWidgets('a withdrawn request is explained to the person who had it', (
    tester,
  ) async {
    final s = demoSchool();
    final r = ask(s, Cast.maya, Cast.anita, tuesday);
    s.leave.withdraw(r.id);
    await show(tester, s, page(Feature.leave, r.id), role: Role.teacher);
    expect(
      find.textContaining('Anything still waiting for you is under Approvals'),
      findsOneWidget,
    );
    expect(find.textContaining('Your other requests'), findsNothing);
  });

  testWidgets('a request that has moved on is not shown to the old teacher', (
    tester,
  ) async {
    final s = demoSchool();
    final r = ask(s, Cast.maya, Cast.anita, tuesday);
    s.directory.setHomeroom('8B', Cast.moreno);
    await show(tester, s, page(Feature.leave, r.id), role: Role.teacher);
    expect(find.text('Withdraw this request'), findsNothing);
    expect(
      find.textContaining('Fever since', findRichText: true),
      findsNothing,
    );
  });

  testWidgets('asking for a child who is in school points to a gate pass', (
    tester,
  ) async {
    final s = demoSchool()..session.signInAs(Cast.anita);
    s.session.pickChild(Cast.leo);
    await show(
      tester,
      s,
      const LeaveForm(),
      role: Role.parent,
      size: const Size(390, 1300),
    );
    expect(
      find.text(
        'Leo is in school today. To collect them early, make a gate pass.',
      ),
      findsOneWidget,
    );
    await shot(tester, 'leave-form-here');
    s.session.pickChild(Cast.maya);
    await settle(tester);
    expect(find.text('Make a gate pass'), findsNothing);
  });

  testWidgets('the form names the principal while there is no class teacher', (
    tester,
  ) async {
    final s = demoSchool()
      ..directory.setActive(Cast.okafor, active: false)
      ..session.signInAs(Cast.anita)
      ..session.pickChild(Cast.maya);
    await show(
      tester,
      s,
      const LeaveForm(),
      role: Role.parent,
      size: const Size(390, 1300),
    );
    expect(find.textContaining('Goes to Dr Cho'), findsOneWidget);
    expect(find.textContaining('the class teacher of 8B'), findsNothing);
  });

  testWidgets('leave pages hold together', (tester) async {
    final s = demoSchool();
    final r = ask(s, Cast.leo, Cast.anita, tuesday);
    s.directory.setHomeroom('5A', Cast.okafor);
    await look(
      tester,
      s,
      'approvals',
      page(Feature.approvals, r.id),
      role: Role.teacher,
    );
  });
}
