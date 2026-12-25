import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/close_page.dart';
import '../../core/core.dart';
import '../../data/data.dart';

/// What the office can still change about a bill, quietly at the end of its
/// page: take it back while nothing is paid, write off the rest once something
/// is, or ask for that again.
class BillChange extends StatelessWidget {
  const BillChange(this.bill, {super.key});

  final Invoice bill;

  Future<void> _takeBack(BuildContext context) async {
    final finance = context.read<FinanceStore>();
    final sent = finance.sentWith(bill);
    final open = [
      for (final i in sent)
        if (i.paid == 0) i.id,
    ];
    final gone = open.length == 1
        ? await _askOne(context)
        : await _askAll(context, sent.length, open);
    if (gone == null || !context.mounted) return;
    Toast.show(
      context,
      gone.length == 1 ? 'Bill taken back' : '${gone.length} bills taken back',
    );
    await closeThen(context, () => finance.takeBack(gone));
  }

  Future<List<String>?> _askOne(BuildContext context) async {
    final sure = await confirm(
      context,
      title: 'Take back ${bill.title}?',
      message:
          "It goes from the family's page and from every total. If they have "
          'read about it, they are told.',
      action: 'Take this bill back',
      cancel: 'Keep it',
      danger: true,
    );
    return sure ? [bill.id] : null;
  }

  /// Lets them take back every copy that went out in one go.
  Future<List<String>?> _askAll(
    BuildContext context,
    int sent,
    List<String> open,
  ) {
    final student = context.read<DirectoryStore>().student(bill.studentId);
    return showSheet<List<String>>(
      context,
      title: 'Take back ${bill.title}?',
      message:
          'Sent ${context.fmt.dayInline(bill.issuedOn)} to $sent students. '
          '${open.length == sent ? 'Nobody has' : '${open.length} have not'} '
          'paid anything yet. Families who have read about it are told.',
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          AppButton(
            'Take back all ${open.length}',
            wide: true,
            kind: ButtonKind.danger,
            onPressed: () => Navigator.pop(context, open),
          ),
          AppButton(
            'Only the one for ${student.firstName}',
            wide: true,
            kind: ButtonKind.danger,
            onPressed: () => Navigator.pop(context, [bill.id]),
          ),
          AppButton(
            'Keep them',
            wide: true,
            kind: ButtonKind.plain,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }

  Future<void> _writeOff(BuildContext context) async {
    final fmt = context.fmt;
    final sure = await confirm(
      context,
      title: 'Write off the last ${fmt.money(bill.balance)}?',
      message:
          'The bill is settled with the ${fmt.money(bill.paid)} that has been '
          'paid, and the family is told that nothing more is due.',
      action: 'Write off ${fmt.money(bill.balance)}',
      cancel: 'Keep asking for it',
      danger: true,
    );
    if (!sure || !context.mounted) return;
    Haptic.success(context);
    context.read<FinanceStore>().writeOff(bill.id);
  }

  Future<void> _askAgain(BuildContext context) async {
    final sure = await confirm(
      context,
      title: 'Ask for the rest after all?',
      message:
          '${context.fmt.money(bill.writtenOff)} is owed again. If the family '
          'has read that it was written off, they are told.',
      action: 'Ask for the rest',
    );
    if (!sure || !context.mounted) return;
    context.read<FinanceStore>().undoWriteOff(bill.id);
  }

  @override
  Widget build(BuildContext context) {
    final (label, change, kind) = switch (bill) {
      _ when bill.paid == 0 => (
        'Take this bill back',
        _takeBack,
        ButtonKind.danger,
      ),
      _ when !bill.isPaid => (
        'Write off the rest',
        _writeOff,
        ButtonKind.danger,
      ),
      _ => ('Ask for the rest after all', _askAgain, ButtonKind.soft),
    };
    if (bill.isPaid && bill.writtenOff == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 30),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: AppButton(
          label,
          kind: kind,
          small: true,
          onPressed: () => change(context),
        ),
      ),
    );
  }
}

/// Asks, then takes back a payment the office wrote down by mistake. True when
/// it is gone.
Future<bool> undoPayment(BuildContext context, Payment payment) async {
  final finance = context.read<FinanceStore>();
  final fmt = context.fmt;
  final bill = finance.invoice(payment.invoiceId)!;
  final again = payment.amount + bill.writtenOff;
  final sure = await confirm(
    context,
    title: 'Take back this payment?',
    message:
        'Do this when it was written down by mistake. '
        '${fmt.money(again)} of ${bill.title} is owed again'
        '${bill.writtenOff > 0 ? ', with what was written off' : ''}, and '
        'receipt ${payment.id} no longer counts.',
    action: 'Take it back',
    cancel: 'Keep it',
    danger: true,
  );
  if (sure) finance.undoPayment(payment.id);
  return sure;
}
