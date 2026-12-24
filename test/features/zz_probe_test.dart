import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/money/money.dart';
import 'package:school_app/features/money/bill.dart';
import 'package:school_app/features/money/invoices.dart';
import 'package:school_app/features/money/payslips.dart';
import 'package:school_app/features/money/spending.dart';
import 'package:school_app/features/money/fees.dart';
import 'package:school_app/features/money/lunch.dart';
import 'package:school_app/features/money/payroll.dart';
import '../support/harness.dart';

Future<void> slide(WidgetTester tester) async {
  final at = tester.getRect(find.byType(SlideAction));
  final g = await tester.startGesture(at.topLeft + const Offset(30, 30));
  await g.moveBy(const Offset(30, 0));
  await tester.pump(const Duration(milliseconds: 16));
  await g.moveBy(Offset(at.width, 0));
  await tester.pump(const Duration(milliseconds: 16));
  await g.up();
  await tester.pump();
}

Future<void> frames(WidgetTester tester, String name, List<int> at) async {
  var now = 0;
  for (final ms in at) {
    while (now + 16 < ms) {
      await tester.pump(const Duration(milliseconds: 16));
      now += 16;
    }
    await tester.pump(Duration(milliseconds: ms - now));
    now = ms;
    await shot(tester, '$name-t$ms');
  }
}

void main() {
  setUpAll(loadAppFonts);
  for (final b in Brightness.values) {
    testWidgets('pay ${b.name}', (tester) async {
      useScreen(tester, Screens.phone);
      await pumpPage(tester, demoSchool(), const FeesPage(), role: Role.parent, brightness: b);
      await settle(tester);
      await tester.tap(find.text('Pay \$35'));
      await settle(tester, 900);
      if (b == Brightness.dark) {
        await tester.tap(find.text('Part of it'));
        await settle(tester, 600);
        await tester.enterText(find.byType(TextField), '20');
        await settle(tester, 400);
      }
      await slide(tester);
      await frames(tester, 'pay-${b.name}', [100, 300, 700, 1200, 1560, 1800, 1960, 2080, 2300, 2400, 2600]);
      await settle(tester);
      await shot(tester, 'pay-${b.name}-end');
    });
    testWidgets('payroll ${b.name}', (tester) async {
      useScreen(tester, Screens.phone);
      await pumpPage(tester, demoSchool(), const PayrollPage(), role: Role.accountant, brightness: b);
      await settle(tester);
      await slide(tester);
      await frames(tester, 'run-${b.name}', [100, 250, 500, 800, 1100, 1300, 1500, 1650, 1800, 2000, 2200, 2500]);
      await settle(tester);
      await shot(tester, 'run-${b.name}-end');
    });
    testWidgets('lunch ${b.name}', (tester) async {
      useScreen(tester, Screens.phone);
      await pumpPage(tester, demoSchool(), const LunchPage(), role: Role.parent, brightness: b);
      await settle(tester);
      await tester.tap(find.text('Wed'));
      await settle(tester, 700);
      await shot(tester, 'lunch-${b.name}-0');
      await tester.tap(find.byWidgetPredicate((w) => w is Pressable && w.selected == false).at(5));
      await frames(tester, 'lunch-${b.name}', [80, 180, 300, 420, 540, 620, 720]);
      await settle(tester, 600);
      await shot(tester, 'lunch-${b.name}-end');
    });
  }

  final pages = <(String, Role, Widget, double)>[
    ('today', Role.accountant, const AccountantToday(), 1250),
    ('fees', Role.parent, const FeesPage(), 1000),
    ('invoices', Role.accountant, const InvoicesPage(), 844),
    ('payslips', Role.teacher, const PayslipsPage(), 1000),
    ('payroll', Role.accountant, const PayrollPage(), 1000),
    ('spending', Role.accountant, const SpendingPage(), 1000),
    ('kitchen', Role.frontDesk, const LunchPage(), 1300),
    ('lunch', Role.student, const LunchPage(), 1100),
    ('billpaid', Role.parent, const BillPage('inv-1-stu-maya'), 1000),
    ('billlate', Role.accountant, const BillPage('inv-bus-stu-096'), 1000),
  ];
  for (final b in Brightness.values) {
    for (final (name, role, page, height) in pages) {
      testWidgets('$name ${b.name}', (tester) async {
        useScreen(tester, Size(390, height));
        await pumpPage(tester, demoSchool(), page, role: role, brightness: b);
        await settle(tester, 2600);
        await shot(tester, 'full-$name-${b.name}');
      });
    }
  }
}
