import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'bits.dart';
import 'receipt_printer.dart';

/// Lets a parent pay all or part of a bill, then prints the receipt.
Future<void> showPaySheet(BuildContext context, String billId) =>
    showSheet<void>(context, builder: (_) => _PaySheet(billId));

/// Ways to pay in the demo. They are only names: nobody is asked for a card
/// number, and nothing is charged.
const _saved = [
  (PayMethod.card, 'Card ending 4242'),
  (PayMethod.bank, 'Bank transfer'),
];

class _PaySheet extends StatefulWidget {
  const _PaySheet(this.billId);

  final String billId;

  @override
  State<_PaySheet> createState() => _PaySheetState();
}

class _PaySheetState extends State<_PaySheet> {
  final _amount = TextEditingController();
  bool _part = false;
  PayMethod _method = PayMethod.card;
  Payment? _payment;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _pay(int amount) {
    FocusScope.of(context).unfocus();
    final payment = context.read<FinanceStore>().pay(
      widget.billId,
      amount: amount,
      method: _method,
      by: context.read<SessionStore>().me.id,
    );
    setState(() => _payment = payment);
  }

  @override
  Widget build(BuildContext context) {
    final bill = context.watch<FinanceStore>().invoice(widget.billId)!;
    final fmt = context.fmt;
    final payment = _payment;
    final typed = parseMoney(_amount.text);
    final amount = _part ? typed ?? 0 : bill.balance;
    final error = payment == null && _part && amount > bill.balance
        ? 'That is more than the ${fmt.money(bill.balance)} left on this bill.'
        : null;
    final ready = amount > 0 && error == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Unfold(
          open: payment == null,
          child: _Form(
            bill: bill,
            part: _part,
            amount: _amount,
            error: error,
            method: _method,
            onPart: (v) => setState(() => _part = v),
            onAmount: () => setState(() {}),
            onMethod: (v) => setState(() => _method = v),
          ),
        ),
        if (payment == null)
          MoneySlide(
            ready ? 'Slide to pay ${fmt.money(amount)}' : 'Slide to pay',
            onDone: ready ? () => _pay(amount) : null,
          )
        else
          ReceiptPrinter(payment),
        Unfold(
          open: payment == null,
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              'Practice payment. No card is charged.',
              textAlign: TextAlign.center,
              style: context.type.small,
            ),
          ),
        ),
      ],
    );
  }
}

/// How much to pay, and with what.
class _Form extends StatelessWidget {
  const _Form({
    required this.bill,
    required this.part,
    required this.amount,
    required this.error,
    required this.method,
    required this.onPart,
    required this.onAmount,
    required this.onMethod,
  });

  final Invoice bill;
  final bool part;
  final TextEditingController amount;
  final String? error;
  final PayMethod method;
  final ValueChanged<bool> onPart;
  final VoidCallback onAmount;
  final ValueChanged<PayMethod> onMethod;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final student = context.read<DirectoryStore>().student(bill.studentId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(bill.title, style: context.type.title),
        Text(
          'For ${student.firstName}. ${fmt.money(bill.balance)} left to pay.',
          style: context.type.body.copyWith(color: context.colors.inkSoft),
        ),
        const SizedBox(height: 18),
        Segments(
          options: const [(false, 'All of it'), (true, 'Part of it')],
          value: part,
          onChanged: onPart,
        ),
        Unfold(
          open: part,
          child: Padding(
            padding: const EdgeInsets.only(top: 16),
            child: MoneyField(
              controller: amount,
              label: 'How much',
              hint: typedMoney(bill.balance ~/ 2),
              error: error,
              action: TextInputAction.done,
              onChanged: (_) => onAmount(),
            ),
          ),
        ),
        const SizedBox(height: 18),
        const FieldLabel('Pay with'),
        const SizedBox(height: 8),
        Choices(
          options: _saved,
          icons: {for (final (m, _) in _saved) m: m.icon},
          value: method,
          onChanged: onMethod,
          wrap: true,
        ),
        const SizedBox(height: 22),
      ],
    );
  }
}
