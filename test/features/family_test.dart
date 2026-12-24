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

/// Every page of the area, for every role that can open it.
final _cases = <(String, Role, Widget Function())>[
  ('today', Role.parent, () => const ParentToday()),
  for (final MapEntry(key: feature, value: build) in familyPages.entries)
    for (final role in feature.roles) (feature.name, role, () => build(null)),
  ('slip to sign', Role.parent, () => _page(Feature.consents, 'form-trip')),
  ('slip signed', Role.parent, () => _page(Feature.consents, 'form-photo')),
  ('slip replies', Role.teacher, () => _page(Feature.consents, 'form-trip')),
  ('slip replies', Role.admin, () => _page(Feature.consents, 'form-photo')),
  ('new slip', Role.teacher, () => const NewSlip()),
  ('new slip', Role.admin, () => const NewSlip()),
  ('request', Role.parent, () => _page(Feature.leave, 'leave-6')),
  ('request', Role.teacher, () => _page(Feature.leave, 'leave-1')),
  ('request', Role.admin, () => _page(Feature.approvals, 'leave-3')),
  ('decided', Role.admin, () => _page(Feature.approvals, 'leave-5')),
  ('leave form', Role.parent, () => const LeaveForm()),
  ('leave form', Role.teacher, () => const LeaveForm()),
  ('leave form', Role.admin, () => const LeaveForm()),
  ('pass form', Role.parent, () => const GatePassForm()),
  ('offer times', Role.teacher, () => const OfferTimes()),
  ('health card', Role.parent, () => _page(Feature.health, Cast.leo)),
  ('health card', Role.frontDesk, () => _page(Feature.health, Cast.leo)),
  ('visit form', Role.frontDesk, () => const VisitForm()),
];

Widget _page(Feature feature, [String? arg]) => appPages.build(feature, arg);

/// A name that reads well in a test report and works as a file name.
String _name((String, Role, Widget Function()) c) =>
    '${c.$1} as ${c.$2.name}'.replaceAll(' ', '-');

void main() {
  setUpAll(loadAppFonts);

  group('opens on a phone:', () {
    for (final c in _cases) {
      testWidgets(_name(c), (tester) async {
        useScreen(tester, Screens.phone);
        await pumpPage(tester, demoSchool(), c.$3(), role: c.$2);
        await settle(tester);
        expect(tester.takeException(), isNull);
        await shot(tester, 'light/${_name(c)}');
      });
    }
  });

  group('fits a small phone with large text in the dark:', () {
    for (final c in _cases) {
      testWidgets(_name(c), (tester) async {
        // Tall enough to lay out the whole page, as narrow as the small phone.
        useScreen(tester, Screens.small);
        await pumpPage(
          tester,
          demoSchool(),
          c.$3(),
          role: c.$2,
          brightness: Brightness.dark,
          textScale: 1.6,
        );
        await settle(tester);
        expect(tester.takeException(), isNull);
        await shot(tester, 'small/${_name(c)}');
      });
    }
  });

  group('stands still with motion off:', () {
    for (final c in _cases) {
      testWidgets(_name(c), (tester) async {
        useScreen(tester, Screens.phone);
        await pumpPage(tester, demoSchool(), c.$3(), role: c.$2, calm: true);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
        expect(tester.hasRunningAnimations, isFalse);
      });
    }
  });
}
