import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/app.dart';
import 'package:school_app/app/feature.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';
import '../support/page_steps.dart';

void main() {
  setUpAll(loadAppFonts);
  late School s;
  setUp(() => s = demoSchool());

  group('a parent whose children have all left', () {
    setUp(
      () => s.directory
        ..setActive(Cast.maya, active: false)
        ..setActive(Cast.leo, active: false),
    );

    testWidgets('comes back through one of them', (tester) async {
      await openPage(tester, s, Feature.people, as: Cast.cho, arg: Cast.anita);
      expect(button('Bring them back'), findsNothing);
      await press(tester, find.text('Leo Fernandes'));
      await press(tester, button('Bring them back'));
      expect(s.directory.person(Cast.anita).active, isTrue);

      s.session.signInAs(Cast.anita);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(SundialApp(school: s));
      await settle(tester, 1500);
      expect(tester.takeException(), isNull);
    });

    testWidgets('has pages that open if they were let back in without one', (
      tester,
    ) async {
      final anita = s.directory.guardian(Cast.anita);
      s.directory.updatePerson(anita.copyWith(leftOn: () => null));
      s.session.signInAs(Cast.anita);
      useScreen(tester, Screens.phone);
      await tester.pumpWidget(SundialApp(school: s));
      await settle(tester, 1500);
      for (final tab in ['Child', 'Fees', 'Chat', 'More']) {
        await tester.tap(find.text(tab).last);
        await settle(tester, 900);
        expect(tester.takeException(), isNull, reason: tab);
      }
    });
  });
}
