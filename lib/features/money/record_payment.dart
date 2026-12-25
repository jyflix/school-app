import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'bits.dart';

/// Writes down money the office has received for a bill.
Future<void> showRecordPayment(BuildContext context, String billId) {
  final bill = context.read<FinanceStore>().invoice(billId)!;
  return showSheet<void>(
    context,
    title: 'Record a payment',
    message:
        '${context.read<DirectoryStore>().nameOf(bill.studentId)}, '
        '${bill.title}. The family gets a receipt.',
    builder: (_) => _RecordPayment(bill),
  );
}

class _RecordPayment extends StatefulWidget {
  const _RecordPayment(this.bill);

  final Invoice bill;

  @override
  State<_RecordPayment> createState() => _RecordPaymentState();
}

class _RecordPaymentState extends State<_RecordPayment> {
  late final _amount = TextEditingController(
    text: typedMoney(widget.bill.balance),
  );
  PayMethod _method = PayMethod.cash;
  String? _error;
  int _refused = 0;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _save() {
    final amount = parseMoney(_amount.text) ?? 0;
    final left = widget.bill.balance;
    final error = switch (amount) {
      0 => 'Type how much was paid.',
      _ when amount > left =>
        'Only ${context.fmt.money(left)} is left on this bill.',
      _ => null,
    };
    if (error != null) {
      Haptic.warn(context);
      return setState(() {
        _error = error;
        _refused++;
      });
    }
    Haptic.success(context);
    final finance = context.read<FinanceStore>();
    final payment = finance.pay(
      widget.bill.id,
      amount: amount,
      method: _method,
      by: context.read<SessionStore>().me.id,
    );
    Toast.show(
      context,
      '${context.fmt.money(amount)} recorded',
      action: 'Undo',
      onAction: () => finance.undoPayment(payment.id),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Shake(
        trigger: _refused,
        child: MoneyField(
          controller: _amount,
          error: _error,
          help: '${context.fmt.money(widget.bill.balance)} is left to pay.',
          action: TextInputAction.done,
          onChanged: (_) => setState(() => _error = null),
        ),
      ),
      const SizedBox(height: 18),
      const FieldLabel('How it was paid'),
      const SizedBox(height: 8),
      Choices(
        options: [
          for (final m in const [PayMethod.cash, PayMethod.bank]) (m, m.label),
        ],
        icons: {for (final m in PayMethod.values) m: m.icon},
        value: _method,
        onChanged: (v) => setState(() => _method = v),
        wrap: true,
      ),
      const SizedBox(height: 24),
      AppButton(
        switch (parseMoney(_amount.text)) {
          null || 0 => 'Record payment',
          final amount => 'Record ${context.fmt.money(amount)}',
        },
        wide: true,
        onPressed: _save,
      ),
    ],
  );
}
