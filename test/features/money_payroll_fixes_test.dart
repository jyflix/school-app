import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/money/bits.dart';

import '../support/harness.dart';
import '../support/page_steps.dart';

void main() {
  setUpAll(loadAppFonts);
  final march = DateTime(2026, 3);

  testWidgets('someone who leaves is still paid for their last month', (
    tester,
  ) async {
    final s = demoSchool();
    await openPage(tester, s, Feature.people, arg: Cast.whitlock, as: Cast.cho);
    await press(tester, button('Mark as left'));
    expect(
      find.textContaining('Their pay for March has not gone out yet'),
      findsOne,
    );
    await shot(tester, '27-ask');
    await press(tester, button('Mark as left').last);
    expect(s.directory.staff(Cast.whitlock).active, isFalse);

    for (final (tag, size, scale, brightness) in const [
      ('light', Size(390, 1900), 1.0, Brightness.light),
      ('dark', Size(390, 1900), 1.0, Brightness.dark),
      ('small', Size(320, 2900), 1.6, Brightness.light),
    ]) {
      await openPage(
        tester,
        s,
        Feature.payroll,
        as: Cast.bell,
        size: size,
        textScale: scale,
        brightness: brightness,
      );
      expect(find.text('Still to pay 20 people'), findsOne);
      if (scale == 1) expect(find.text('Left 17 Mar'), findsOne);
      await shot(tester, '27-payroll-$tag');
      await press(tester, find.text('Mr Whitlock'));
      expect(find.text('Gross pay, 17 of 31 days'), findsOne);
      expect(find.text('English teacher. Left 17 Mar'), findsOne);
      await shot(tester, '27-pay-$tag');
      expect(tester.takeException(), isNull);
    }

    await openPage(tester, s, Feature.payroll, as: Cast.bell);
    tester.widget<MoneySlide>(find.byType(MoneySlide)).onDone!();
    await settle(tester, 2600);
    expect(s.finance.payslipsFor(Cast.whitlock).first.month, march);
    await tester.pumpWidget(const SizedBox());
  });
}
