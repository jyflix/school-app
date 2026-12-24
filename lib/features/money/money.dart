import 'package:material_ui/material_ui.dart';

import '../../app/nav.dart';
import '../../app/today_frame.dart';
import '../../core/core.dart';

class AccountantToday extends StatelessWidget {
  const AccountantToday({super.key});

  @override
  Widget build(BuildContext context) => TodayFrame(
    momentAt: (minute) => bellMoment(context, minute),
    children: const [],
  );
}

/// Pages for this part of the app.
final moneyPages = <Feature, PageBuilder>{
  Feature.fees: (arg) => PageFrame(title: Feature.fees.title),
  Feature.invoices: (arg) => PageFrame(title: Feature.invoices.title),
  Feature.spending: (arg) => PageFrame(title: Feature.spending.title),
  Feature.payroll: (arg) => PageFrame(title: Feature.payroll.title),
  Feature.payslips: (arg) => PageFrame(title: Feature.payslips.title),
  Feature.financeReport: (arg) => PageFrame(title: Feature.financeReport.title),
  Feature.canteen: (arg) => PageFrame(title: Feature.canteen.title),
};
