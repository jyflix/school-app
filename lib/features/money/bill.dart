import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/contact.dart';
import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'bits.dart';
import 'pay_sheet.dart';
import 'receipt.dart';
import 'record_payment.dart';
import 'slip.dart';

/// One bill: what it is for, what has been paid, and what to do about the rest.
/// A parent can pay it; the office can record money, remind the family or call.
class BillPage extends StatelessWidget {
  const BillPage(this.billId, {super.key});

  final String billId;

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceStore>();
    context.select((SchoolClock c) => c.today);
    final session = context.watch<SessionStore>();
    final directory = context.read<DirectoryStore>();
    final bill = finance.invoice(billId);
    final student = bill == null ? null : directory.find(bill.studentId);
    final office = session.role != Role.parent;
    if (bill == null ||
        student is! Student ||
        !(office || student.guardianIds.contains(session.me.id))) {
      return const PageFrame(
        title: 'Bill',
        children: [
          EmptyState(
            title: 'This bill is not here',
            message: 'It may have been taken back. Ask the school office.',
            moment: 1.25,
          ),
        ],
      );
    }
    final receipts = finance.payments(invoiceId: bill.id);
    return PageFrame(
      title: bill.title,
      subtitle: 'For ${student.name}, ${student.classId}',
      bottom: bill.isPaid
          ? null
          : office
          ? _OfficeActions(bill)
          : AppButton(
              'Pay ${context.fmt.money(bill.balance)}',
              wide: true,
              onPressed: () => showPaySheet(context, bill.id),
            ),
      // Not in [children]: those are built again when they have finished moving
      // in, and the stamp would land twice.
      slivers: [
        PageFrame.gutter(
          context,
          sliver: SliverList.list(
            children: [
              const SizedBox(height: 22),
              _BillPaper(bill),
              if (receipts.isNotEmpty)
                Section(
                  title: receipts.length == 1 ? 'Receipt' : 'Receipts',
                  child: Rows(
                    indent: 58,
                    children: [for (final r in receipts) _ReceiptRow(r)],
                  ),
                ),
              if (office) _Family(bill, student),
            ],
          ),
        ),
      ],
      children: [
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Left to pay', style: context.type.small),
              BigMoney(bill.balance),
              const SizedBox(height: 4),
              StatusLine.bill(bill, context.fmt),
            ],
          ),
        ),
      ],
    );
  }
}

/// The bill itself, on paper. It is stamped once nothing is left to pay.
class _BillPaper extends StatelessWidget {
  const _BillPaper(this.bill);

  final Invoice bill;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final type = context.type;
    return TornPaper(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      radius: Corners.tile,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.read<DirectoryStore>().info.name, style: type.heading),
          Text('Sent ${fmt.longDate(bill.issuedOn)}', style: type.small),
          const DashedRule(),
          for (final l in bill.lines) SlipLine(l.label, fmt.money(l.amount)),
          const DashedRule(),
          Stack(
            alignment: Alignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SlipLine('Total', fmt.money(bill.total), strong: true),
                  SlipLine('Paid so far', fmt.money(bill.paid)),
                  SlipLine('Left to pay', fmt.money(bill.balance)),
                ],
              ),
              if (bill.isPaid)
                const ExcludeSemantics(child: Stamp('PAID', size: 27)),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  const _ReceiptRow(this.payment);

  final Payment payment;

  @override
  Widget build(BuildContext context) => RowTile(
    leading: IconMark(payment.method.icon, quiet: true),
    title: payment.method.label,
    subtitle: '${context.fmt.dayTime(payment.paidAt)}, ${payment.id}',
    trailing: Text(
      context.fmt.money(payment.amount),
      style: context.type.number,
    ),
    onTap: () => showReceipt(context, payment),
  );
}

/// What the office can do about a bill that is not paid.
class _OfficeActions extends StatelessWidget {
  const _OfficeActions(this.bill);

  final Invoice bill;

  @override
  Widget build(BuildContext context) {
    final reminded = bill.remindedAt;
    final today = reminded != null && sameDay(reminded, context.fmt.now);
    final family = context.read<DirectoryStore>().guardiansOf(bill.studentId);
    return ButtonPair(
      even: false,
      quiet: AppButton(
        today
            ? 'Reminded today'
            : 'Remind ${family.length == 1 ? family.first.firstName : 'family'}',
        kind: ButtonKind.soft,
        onPressed: today
            ? null
            : () {
                Haptic.success(context);
                context.read<FinanceStore>().remind([bill.id]);
              },
      ),
      main: AppButton(
        'Record a payment',
        wide: true,
        onPressed: () => showRecordPayment(context, bill.id),
      ),
    );
  }
}

/// Who to talk to about a bill, and when they were last reminded.
class _Family extends StatelessWidget {
  const _Family(this.bill, this.student);

  final Invoice bill;
  final Student student;

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<DirectoryStore>();
    final fmt = context.fmt;
    final about = '${bill.title} for ${student.name}';
    return Section(
      title: 'Family',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final g in directory.guardiansOf(student.id))
            PersonTile(
              g,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RoundButton(
                    icon: Symbols.mail_rounded,
                    label: 'Email ${g.firstName}',
                    color: context.colors.accent,
                    fill: 1,
                    onTap: () => sendEmail(context, g.email, subject: about),
                  ),
                  RoundButton(
                    icon: Symbols.call_rounded,
                    label: 'Call ${g.firstName}',
                    color: context.colors.accent,
                    fill: 1,
                    onTap: () => callNumber(context, g.phone),
                  ),
                ],
              ),
            ),
          if (!bill.isPaid) ...[
            const SizedBox(height: 6),
            Swap(
              value: bill.remindedAt,
              child: StatusLine(switch (bill.remindedAt) {
                null => 'No reminder sent yet',
                final at => 'Last reminder: ${fmt.dayTimeInline(at)}',
              }, icon: Symbols.notifications_rounded),
            ),
          ],
        ],
      ),
    );
  }
}
