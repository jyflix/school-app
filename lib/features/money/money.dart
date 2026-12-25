import '../../app/nav.dart';
import 'bill.dart';
import 'fees.dart';
import 'finance_report.dart';
import 'invoices.dart';
import 'lunch.dart';
import 'payroll.dart';
import 'payslips.dart';
import 'spending.dart';

export 'accountant_today.dart';

/// Pages for this part of the app.
final moneyPages = <Feature, PageBuilder>{
  // One bill, or `/student` for all that one child has.
  Feature.fees: (arg) => switch (arg) {
    null => const FeesPage(),
    final a when a.startsWith('/') => FeesPage(studentId: a.substring(1)),
    final a => BillPage(a),
  },
  Feature.invoices: (arg) => arg == null ? const InvoicesPage() : BillPage(arg),
  Feature.spending: (_) => const SpendingPage(),
  Feature.payroll: (_) => const PayrollPage(),
  Feature.payslips: (_) => const PayslipsPage(),
  Feature.financeReport: (_) => const FinanceReportPage(),
  Feature.canteen: (arg) => LunchPage(studentId: arg),
};
