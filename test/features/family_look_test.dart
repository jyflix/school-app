import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/family/family.dart';
import 'package:school_app/features/family/gate_pass_form.dart';
import 'package:school_app/features/family/leave_form.dart';
import 'package:school_app/features/family/offer_times.dart';
import 'package:school_app/features/family/slip_new.dart';
import 'package:school_app/features/family/visit_form.dart';

import '../support/harness.dart';

Widget _page(Feature feature, [String? arg]) => appPages.build(feature, arg);

final _cases = <(String, Role, double, Widget Function())>[
  ('today', Role.parent, 1900, () => const ParentToday()),
  ('child', Role.parent, 1900, () => _page(Feature.child)),
  ('pass', Role.parent, 844, () => _page(Feature.gatePass)),
  ('passform', Role.parent, 1300, () => const GatePassForm()),
  ('meet', Role.parent, 1400, () => _page(Feature.meetings)),
  ('slips', Role.parent, 844, () => _page(Feature.consents)),
  ('slip', Role.parent, 1100, () => _page(Feature.consents, 'form-trip')),
  ('signed', Role.parent, 1300, () => _page(Feature.consents, 'form-photo')),
  ('health', Role.parent, 1000, () => _page(Feature.health)),
  ('healthleo', Role.parent, 1000, () => _page(Feature.health, Cast.leo)),
  ('leave', Role.parent, 844, () => _page(Feature.leave)),
  ('leave6', Role.parent, 1000, () => _page(Feature.leave, 'leave-6')),
  ('leaveform', Role.parent, 1400, () => const LeaveForm()),
  ('tmeet', Role.teacher, 1300, () => _page(Feature.meetings)),
  ('toffer', Role.teacher, 900, () => const OfferTimes()),
  ('tslips', Role.teacher, 900, () => _page(Feature.consents)),
  ('tslip', Role.teacher, 1100, () => _page(Feature.consents, 'form-trip')),
  ('tnewslip', Role.teacher, 1000, () => const NewSlip()),
  ('tapprove', Role.teacher, 1000, () => _page(Feature.approvals)),
  ('tleave', Role.teacher, 844, () => _page(Feature.leave)),
  ('aslips', Role.admin, 1100, () => _page(Feature.consents)),
  ('aapprove', Role.admin, 1000, () => _page(Feature.approvals)),
  ('sickbay', Role.frontDesk, 1100, () => _page(Feature.health)),
  ('visit', Role.frontDesk, 1100, () => const VisitForm()),
  ('dhealth', Role.frontDesk, 1100, () => _page(Feature.health, Cast.leo)),
  ('spass', Role.student, 844, () => _page(Feature.gatePass)),
  ('shealth', Role.student, 1000, () => _page(Feature.health)),
];

void main() {
  setUpAll(loadAppFonts);
  for (final c in _cases) {
    testWidgets('small ${c.$1}', (tester) async {
      useScreen(tester, Size(320, c.$3 * 1.8));
      await pumpPage(
        tester,
        demoSchool(),
        c.$4(),
        role: c.$2,
        brightness: Brightness.dark,
        textScale: 1.6,
      );
      await settle(tester, 2600);
      await shot(tester, 'small-${c.$1}');
      expect(tester.takeException(), isNull);
    });
  }
  for (final b in Brightness.values) {
    for (final c in _cases) {
      testWidgets('look ${b.name} ${c.$1}', (tester) async {
        useScreen(tester, Size(390, c.$3));
        await pumpPage(tester, demoSchool(), c.$4(), role: c.$2, brightness: b);
        await settle(tester, 2600);
        await shot(tester, '${b.name}-${c.$1}');
        tester.takeException();
      });
    }
  }
}
