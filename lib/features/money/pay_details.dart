import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'bits.dart';
import 'money_pdf.dart';

/// Opens one person's pay for one month.
Future<void> showPay(
  BuildContext context,
  Staff staff,
  Payslip slip, {
  required bool paid,
}) => showSheet<void>(
  context,
  builder: (context) {
    final fmt = context.fmt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Avatar(staff, size: 52),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(staff.displayName, style: context.type.heading),
                  Text(staff.title, style: context.type.small),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text('Net pay for ${fmt.month(slip.month)}', style: context.type.small),
        BigMoney(slip.net, size: 46),
        const SizedBox(height: 4),
        paid
            ? StatusLine(
                'Paid ${fmt.dayInline(slip.paidAt)}',
                icon: Symbols.check_circle_rounded,
                tone: Tone.good,
              )
            : const StatusLine('Not paid yet', icon: Symbols.schedule_rounded),
        const SizedBox(height: 22),
        PayBreakdown(slip),
        if (paid) ...[
          const SizedBox(height: 20),
          AppButton(
            'Share as PDF',
            wide: true,
            kind: ButtonKind.soft,
            icon: Symbols.ios_share_rounded,
            onPressed: () => sharePayslip(context, staff, slip),
          ),
        ],
      ],
    );
  },
);

/// Gross pay as one bar, divided into what is kept back and what is paid out.
class PayBreakdown extends StatelessWidget {
  const PayBreakdown(this.slip, {super.key});

  final Payslip slip;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final parts = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: Row(
            children: [
              Expanded(child: Text('Gross pay', style: type.row)),
              Text(context.fmt.money(slip.gross), style: type.number),
            ],
          ),
        ),
        const SizedBox(height: 10),
        ShareBar(
          format: context.fmt.money,
          parts: [
            (
              name: 'Net pay',
              value: slip.net.toDouble(),
              color: p.series[0],
              icon: null,
            ),
            (
              name: 'Deductions',
              value: slip.deductions.toDouble(),
              color: p.series[1],
              icon: null,
            ),
          ],
        ),
      ],
    );
    // The room it takes to set each part on one line. On a narrow sheet with
    // large text it gets a little smaller instead of breaking a word.
    final needs = 72 + 150 * MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, box) => FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(width: math.max(box.maxWidth, needs), child: parts),
      ),
    );
  }
}
