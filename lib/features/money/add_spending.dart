import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'bits.dart';

/// Writes down something the school has bought. Returns the month it counts
/// towards, or null when nothing was added.
Future<DateTime?> showAddSpending(BuildContext context) => showSheet<DateTime>(
  context,
  title: 'Add spending',
  builder: (_) => const _AddSpending(),
);

class _AddSpending extends StatefulWidget {
  const _AddSpending();

  @override
  State<_AddSpending> createState() => _AddSpendingState();
}

class _AddSpendingState extends State<_AddSpending> {
  final _title = TextEditingController();
  final _vendor = TextEditingController();
  final _amount = TextEditingController();
  final _titleField = GlobalKey();
  final _vendorField = GlobalKey();
  final _amountField = GlobalKey();
  ExpenseCategory _category = ExpenseCategory.supplies;
  DateTime? _date;

  /// Problems show only after the first try to save.
  bool _tried = false;
  int _refused = 0;

  @override
  void dispose() {
    _title.dispose();
    _vendor.dispose();
    _amount.dispose();
    super.dispose();
  }

  int get _cents => parseMoney(_amount.text) ?? 0;

  /// The first field that still needs something.
  GlobalKey? get _missing => _title.text.trim().isEmpty
      ? _titleField
      : _cents == 0
      ? _amountField
      : _vendor.text.trim().isEmpty
      ? _vendorField
      : null;

  void _save(DateTime today) {
    if (_missing?.currentContext case final field?) {
      Haptic.warn(context);
      setState(() {
        _tried = true;
        _refused++;
      });
      // The button is a long way below the fields, and the keyboard may be up.
      Scrollable.ensureVisible(
        field,
        alignment: .1,
        duration: context.motion(Motion.slow),
        curve: Motion.enter,
      );
      return;
    }
    final date = _date ?? today;
    Haptic.success(context);
    context.read<FinanceStore>().addExpense(
      title: _title.text.trim(),
      vendor: _vendor.text.trim(),
      category: _category,
      amount: _cents,
      spentOn: date,
      by: context.read<SessionStore>().me.id,
    );
    Navigator.pop(context, DateTime(date.year, date.month));
  }

  @override
  Widget build(BuildContext context) {
    final today = context.select((SchoolClock c) => c.today);
    String? unless(bool ok, String problem) => _tried && !ok ? problem : null;
    void changed(String _) => setState(() {});
    return KeepWriting(
      fields: [_title, _vendor, _amount],
      child: Shake(
        trigger: _refused,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 18,
          children: [
            AppField(
              key: _titleField,
              label: 'What was it?',
              hint: 'Printer paper',
              controller: _title,
              error: unless(
                _title.text.trim().isNotEmpty,
                'Say what was bought.',
              ),
              onChanged: changed,
            ),
            MoneyField(
              key: _amountField,
              controller: _amount,
              label: 'How much',
              hint: '0.00',
              error: unless(_cents > 0, 'Type how much it cost.'),
              onChanged: changed,
            ),
            AppField(
              key: _vendorField,
              label: 'Who was paid?',
              hint: 'Shop or company',
              controller: _vendor,
              action: TextInputAction.done,
              capitalization: TextCapitalization.words,
              error: unless(
                _vendor.text.trim().isNotEmpty,
                'Say which shop or company was paid.',
              ),
              onChanged: changed,
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                const FieldLabel('What kind of spending?'),
                Choices(
                  options: [
                    for (final c in ExpenseCategory.values) (c, c.label),
                  ],
                  icons: {for (final c in ExpenseCategory.values) c: c.icon},
                  value: _category,
                  onChanged: (c) => setState(() => _category = c),
                  wrap: true,
                ),
              ],
            ),
            DateField(
              label: 'When',
              value: _date ?? today,
              last: today,
              onChanged: (d) => setState(() => _date = d),
            ),
            AppButton(
              _cents == 0 ? 'Add spending' : 'Add ${context.fmt.money(_cents)}',
              wide: true,
              onPressed: () => _save(today),
            ),
          ],
        ),
      ),
    );
  }
}
