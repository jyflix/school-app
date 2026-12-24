import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/feature.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/account/student_today.dart';
import 'package:school_app/features/family/parent_today.dart';
import 'package:school_app/features/money/bits.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<void> open(
    WidgetTester tester,
    School school,
    Feature feature, {
    String? arg,
    required String as,
    Size size = const Size(390, 1700),
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    school.session.signInAs(as);
    useScreen(tester, size);
    await pumpPage(
      tester,
      school,
      appPages.build(feature, arg),
      textScale: textScale,
      brightness: brightness,
    );
    await settle(tester);
  }

  /// Maya has the first thing on today's menu, orders have closed, and only now
  /// does the school learn that she must not have it.
  School unsafeLunch() {
    final (s, pass) = tickingSchool();
    final dish = s.canteen.menuOn(s.clock.today).first;
    s.canteen.order(Cast.maya, s.clock.today, [dish.id]);
    pass(const Duration(hours: 1, minutes: 20));
    s.directory.updatePerson(
      s.directory.student(Cast.maya).copyWith(allergies: [dish.contains.first]),
    );
    s.canteen.recheck(Cast.maya);
    return s;
  }

  for (final (screen, scale, brightness) in const [
    (Size(390, 1500), 1.0, Brightness.light),
    (Size(390, 1500), 1.0, Brightness.dark),
    (Size(320, 1500), 1.6, Brightness.light),
  ]) {
    testWidgets(
      'an unsafe lunch is never confirmed, $screen ${brightness.name}',
      (tester) async {
        final s = unsafeLunch();
        final name = '${screen.width.round()}-${brightness.name}';
        await open(
          tester,
          s,
          Feature.canteen,
          arg: Cast.maya,
          as: Cast.anita,
          size: screen,
          textScale: scale,
          brightness: brightness,
        );
        expect(find.textContaining('Maya is allergic to. Orders'), findsOne);
        expect(find.textContaining('Ordered for'), findsNothing);
        expect(find.byType(DrawnTick), findsNothing);
        await shot(tester, 'unsafe-parent-$name');

        await open(
          tester,
          s,
          Feature.canteen,
          as: Cast.mbeki,
          size: screen,
          textScale: scale,
          brightness: brightness,
        );
        expect(
          tester.getTopLeft(find.text('Do not serve')).dy,
          lessThan(tester.getTopLeft(find.text('To cook')).dy),
        );
        expect(find.textContaining('Maya Fernandes'), findsOne);
        await shot(tester, 'unsafe-kitchen-$name');
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets('a month nobody was paid for can still be paid', (tester) async {
    final (s, pass) = tickingSchool();
    pass(const Duration(days: 15));
    final march = DateTime(2026, 3), april = DateTime(2026, 4);
    // Whoever joins in April was not here in March.
    final late = s.directory.hire(
      name: 'Nadia Karim',
      role: Role.teacher,
      title: 'Supply teacher',
      phone: '555 0100',
    );
    expect(s.finance.unpaidMonths(), [march, april]);
    expect(s.finance.unpaidStaff(march), isNot(contains(late)));
    expect(s.finance.unpaidStaff(april), contains(late));

    await open(tester, s, Feature.payroll, as: Cast.bell);
    expect(find.text('March is over and not paid yet'), findsOne);
    await shot(tester, 'payroll-late');
    final waiting = s.finance.unpaidStaff(march).length;
    tester.widget<MoneySlide>(find.byType(MoneySlide)).onDone!();
    await settle(tester, 2600);
    expect(find.text('March'), findsWidgets);
    expect(s.finance.payslipsIn(march), hasLength(waiting));
    expect(s.finance.unpaidMonths(), [april]);
    expect(
      s.inbox.forPerson(Cast.okafor).first.body,
      'Your payslip for March is ready.',
    );

    await open(tester, s, Feature.payslips, as: late.id);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('words on a payslip can be read at night', (tester) async {
    for (final role in [Role.teacher, Role.driver, Role.accountant]) {
      final s = demoSchool();
      await open(
        tester,
        s,
        Feature.payslips,
        as: Cast.demoFor[role]!,
        brightness: Brightness.dark,
      );
      final link = tester.widget<Text>(find.text('See how it adds up'));
      double light(Color c) => c.computeLuminance() + .05;
      const paper = Color(0xFFE2DBC8);
      expect(
        light(paper) / light(link.style!.color!),
        greaterThan(4.5),
        reason: role.name,
      );
      await shot(tester, 'payslip-${role.name}');
    }
  });

  testWidgets('a lunch can be changed today, and the wallet follows', (
    tester,
  ) async {
    final s = demoSchool();
    final before = s.canteen.balance(Cast.maya);
    s.canteen.order(Cast.maya, s.clock.today, [
      s.canteen.menuOn(s.clock.today).first.id,
    ]);
    await open(tester, s, Feature.canteen, as: Cast.anita, arg: Cast.maya);
    expect(find.text('Ordered for today'), findsOne);
    await shot(tester, 'lunch-today');
    await tester.tap(find.text('Cancel lunch'));
    await settle(tester, 600);
    await tester.tap(find.text('Cancel lunch').last);
    await settle(tester, 900);
    expect(s.canteen.orderFor(Cast.maya, s.clock.today), isNull);
    expect(s.canteen.balance(Cast.maya), before);
  });

  testWidgets('a family is reminded of a bill once a day', (tester) async {
    final s = demoSchool();
    final bill = s.finance.overdue.first;
    final parent = s.directory.student(bill.studentId).guardianIds.first;
    s.finance.remind([bill.id]);
    final heard = s.inbox.forPerson(parent).length;
    s.finance.remind([bill.id]);
    expect(s.inbox.forPerson(parent), hasLength(heard));

    await open(tester, s, Feature.invoices, as: Cast.bell);
    await tester.longPress(
      find.textContaining(s.directory.nameOf(bill.studentId)),
    );
    await settle(tester);
    expect(find.text('Reminded today'), findsOne);
  });

  testWidgets('today warns of an unsafe lunch', (tester) async {
    for (final (who, page) in const [
      (Cast.anita, ParentToday()),
      (Cast.maya, StudentToday()),
    ]) {
      final s = unsafeLunch()..session.signInAs(who);
      if (who == Cast.anita) s.session.pickChild(Cast.maya);
      useScreen(tester, const Size(390, 2400));
      await pumpPage(tester, s, page);
      await settle(tester);
      expect(find.text('Allergy'), findsOne, reason: who);
      await shot(tester, 'unsafe-today-$who');
      await tester.pumpWidget(const SizedBox());
    }
  });
}
