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

  void _save(DateTime today) {
    final title = _title.text.trim();
    final vendor = _vendor.text.trim();
    if (title.isEmpty || vendor.isEmpty || _cents == 0) {
      Haptic.warn(context);
      return setState(() {
        _tried = true;
        _refused++;
      });
    }
    final date = _date ?? today;
    Haptic.success(context);
    context.read<FinanceStore>().addExpense(
      title: title,
      vendor: vendor,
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
    return Shake(
      trigger: _refused,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 18,
        children: [
          AppField(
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
            controller: _amount,
            label: 'How much',
            hint: '0.00',
            error: unless(_cents > 0, 'Type how much it cost.'),
            onChanged: changed,
          ),
          AppField(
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
                options: [for (final c in ExpenseCategory.values) (c, c.label)],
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
    );
  }
}
