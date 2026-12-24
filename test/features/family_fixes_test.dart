import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/family/gate_pass_form.dart';
import 'package:school_app/features/family/gate_ticket.dart';
import 'package:school_app/features/family/slip_new.dart';
import 'package:school_app/features/family/ticket_halves.dart';
import 'package:school_app/features/family/visit_form.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<void> tap(WidgetTester tester, Finder what, [int ms = 700]) async {
    await tester.ensureVisible(what);
    await settle(tester, 300);
    await tester.tap(what);
    await settle(tester, ms);
  }

  for (final (name, form, role) in [
    ('slip', const NewSlip(), Role.teacher),
    ('gate pass', const GatePassForm(), Role.parent),
    ('sick bay visit', const VisitForm(), Role.frontDesk),
  ]) {
    testWidgets('a $name that was begun is not lost by going back', (
      tester,
    ) async {
      useScreen(tester, const Size(390, 1500));
      await pumpPage(
        tester,
        demoSchool(),
        Builder(
          builder: (context) => Center(
            child: AppButton('Open', onPressed: () => context.push(form)),
          ),
        ),
        role: role,
      );
      await tap(tester, find.text('Open'));
      // Nothing written, nothing to ask.
      await tap(tester, roundButton('Back'));
      expect(find.text('Open').hitTestable(), findsOneWidget);

      await tap(tester, find.text('Open'));
      await tester.enterText(find.byType(TextField).last, 'Dentist');
      await tester.pump();
      await tap(tester, roundButton('Back'));
      await tap(tester, find.text('Keep writing'));
      expect(find.text('Dentist'), findsWidgets);
      await tap(tester, roundButton('Back'));
      await tap(tester, find.text('Leave'));
      expect(find.text('Open').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a pass has one shape from the slot to the page', (tester) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool();
    final pass = s.frontDesk.createPass(
      studentId: Cast.maya,
      createdBy: Cast.anita,
      pickupBy: 'Anita Fernandes',
      relation: 'Mother',
      pickupAt: DateTime(2026, 3, 17, 10, 55),
      reason: 'Dentist',
    );
    await pumpPage(
      tester,
      s,
      PageFrame(
        title: 'Pass',
        children: [
          GateTicket(pass, printed: true, foot: const SizedBox(height: 10)),
        ],
      ),
      role: Role.parent,
    );
    await tester.pump();
    final sizes = <Size>{};
    for (var ms = 0; ms < 1500; ms += 50) {
      await tester.pump(const Duration(milliseconds: 50));
      sizes.add(tester.getSize(find.byType(TicketBody)));
      if (ms % 200 == 0) await shot(tester, 'print-$ms');
    }
    expect(sizes, hasLength(1));
  });

  testWidgets('a signed letter keeps its size with large text', (tester) async {
    useScreen(tester, Screens.small);
    final s = demoSchool();
    await pumpPage(
      tester,
      s,
      appPages.build(Feature.consents, 'form-trip'),
      role: Role.parent,
      textScale: 1.6,
    );
    await settle(tester);
    await tap(tester, find.text('I agree'));
    await tester.ensureVisible(find.byType(PenPad));
    await settle(tester, 300);
    await tester.drag(find.byType(PenPad), const Offset(90, 10));
    await settle(tester, 300);
    await tap(tester, find.text('Sign for Maya'), 600);
    await shot(tester, 'small-away');
    await settle(tester, 3000);
    expect(s.family.form('form-trip')!.answerFor(Cast.maya), isNotNull);
    expect(tester.takeException(), isNull);
  });
}
