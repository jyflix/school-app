import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'bill_changes.dart';
import 'bits.dart';
import 'money_pdf.dart';
import 'slip.dart';

/// What was still owed on a bill straight after one of its payments. Anything
/// written off was written off later.
int leftAfter(FinanceStore finance, Payment payment) {
  final bill = finance.invoice(payment.invoiceId)!;
  final later = finance
      .payments(invoiceId: bill.id)
      .takeWhile((p) => p.id != payment.id);
  return bill.total - bill.paid + later.fold(0, (sum, p) => sum + p.amount);
}

/// Who a payment came from: the parent who made it, or the person in the office
/// who wrote it down.
(String, String) paidByLine(DirectoryStore directory, Payment payment) => (
  directory.find(payment.paidBy) is Guardian ? 'Received from' : 'Recorded by',
  directory.nameOf(payment.paidBy),
);

/// A payment, as the slip of paper the family keeps.
class Receipt extends StatelessWidget {
  const Receipt(this.payment, {super.key});

  final Payment payment;

  static const width = 290.0;

  /// The clear space at the foot of the paper, for the stamp.
  static const _stampRoom = 78.0;
  static const _bottom = 20.0;

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceStore>();
    final bill = finance.invoice(payment.invoiceId)!;
    // It is a picture of a receipt, so it keeps its proportions when text is
    // very large. The bill itself has the same facts at full size.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: PaperInk(
        builder: (context, sheet) => SizedBox(
          width: width,
          child: TornPaper(
            color: sheet,
            padding: const EdgeInsets.fromLTRB(20, 18, 20, _bottom),
            radius: 4,
            child: _lines(context, bill, leftAfter(finance, payment)),
          ),
        ),
      ),
    );
  }

  Widget _lines(BuildContext context, Invoice bill, int left) {
    final type = context.type;
    final fmt = context.fmt;
    final directory = context.read<DirectoryStore>();
    final student = directory.student(bill.studentId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          directory.info.name,
          textAlign: TextAlign.center,
          style: type.heading,
        ),
        Text(
          directory.info.address,
          textAlign: TextAlign.center,
          style: type.caption,
        ),
        const DashedRule(),
        Text(bill.title, style: type.row),
        Text(
          '${student.name}, ${student.classId}',
          style: type.small.copyWith(height: 1.3),
        ),
        const DashedRule(),
        MergeSemantics(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(child: Text('Paid', style: type.row)),
              Text(
                fmt.money(payment.amount),
                style: type.figure.copyWith(fontSize: 30, height: 1.1),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        SlipLine('Left to pay', fmt.money(left)),
        if (bill.writtenOff > 0)
          SlipLine('Written off later', fmt.money(bill.writtenOff)),
        SlipLine('Paid by', payment.method.label),
        SlipLine('Receipt', payment.id),
        SlipLine(fmt.longDate(payment.paidAt), fmt.time(payment.paidAt)),
        const DashedRule(),
        SizedBox(
          height: _stampRoom,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(switch (directory.find(payment.paidBy)) {
              Guardian g => 'Thank you,\n${g.firstName}',
              _ => 'Recorded by\n${directory.nameOf(payment.paidBy)}',
            }, style: type.caption),
          ),
        ),
      ],
    );
  }
}

/// The stamp in its place on a [Receipt]. Goes over one in a [Stack], because it
/// comes down from above the paper.
class ReceiptStamp extends StatelessWidget {
  const ReceiptStamp(this.payment, {super.key, this.onLand});

  final Payment payment;
  final VoidCallback? onLand;

  @override
  Widget build(BuildContext context) {
    final settled = leftAfter(context.read<FinanceStore>(), payment) == 0;
    // Stamped on light paper, so the ink does not change with the theme.
    final ink = Palette.of(Role.parent, Brightness.light);
    return Positioned(
      right: 16,
      bottom: Receipt._bottom,
      height: Receipt._stampRoom,
      child: Center(
        child: Stamp(
          settled ? 'PAID' : 'PART PAID',
          detail: context.fmt.shortDate(payment.paidAt).toUpperCase(),
          color: settled ? ink.goodText : ink.warnText,
          size: settled ? 32 : 22,
          angle: -.1,
          onLand: onLand,
        ),
      ),
    );
  }
}

/// What can be done with a receipt.
class ReceiptActions extends StatelessWidget {
  const ReceiptActions(this.payment, {super.key});

  final Payment payment;

  @override
  Widget build(BuildContext context) => ButtonPair(
    quiet: AppButton(
      'Share receipt',
      wide: true,
      kind: ButtonKind.soft,
      onPressed: () => shareReceipt(context, payment),
    ),
    main: AppButton(
      'Done',
      wide: true,
      onPressed: () => Navigator.pop(context),
    ),
  );
}

/// Opens an earlier receipt. The office can take back what it wrote down.
Future<void> showReceipt(BuildContext context, Payment payment) => showSheet(
  context,
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Stack(
            clipBehavior: Clip.none,
            children: [Receipt(payment), ReceiptStamp(payment)],
          ),
        ),
      ),
      const SizedBox(height: 18),
      ReceiptActions(payment),
      if (context.read<SessionStore>().role.isStaff &&
          context.read<FinanceStore>().isByOffice(payment)) ...[
        const SizedBox(height: 14),
        Center(
          child: AppButton(
            'Take this payment back',
            kind: ButtonKind.danger,
            small: true,
            onPressed: () async {
              final gone = await undoPayment(context, payment);
              if (gone && context.mounted) Navigator.pop(context);
            },
          ),
        ),
      ],
    ],
  ),
);
