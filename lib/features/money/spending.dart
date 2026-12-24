import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'add_spending.dart';
import 'bits.dart';

/// What the school has spent, a month at a time.
class SpendingPage extends StatefulWidget {
  const SpendingPage({super.key});

  @override
  State<SpendingPage> createState() => _SpendingPageState();
}

class _SpendingPageState extends State<SpendingPage> {
  DateTime? _month;

  /// Shows only one kind of spending in the list, or all of it when null.
  ExpenseCategory? _only;

  Future<void> _add() async {
    final month = await showAddSpending(context);
    // Go to the month it was added to, so the new entry is on screen.
    if (month != null && mounted) {
      setState(() {
        _month = month;
        _only = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceStore>();
    final today = context.select((SchoolClock c) => c.today);
    final month = _month ?? DateTime(today.year, today.month);
    final all = finance.expenses(month: month);
    final byCategory = finance.byCategory(month: month);
    final only = byCategory.any((c) => c.category == _only) ? _only : null;
    final shown = [
      for (final e in all)
        if (only == null || e.category == only) e,
    ];
    final total = finance.spentIn(month);
    return PageFrame(
      title: 'Spending',
      floating: FloatingAction(
        'Add spending',
        icon: Symbols.add_rounded,
        onTap: _add,
      ),
      slivers: [
        PageFrame.gutter(
          context,
          sliver: all.isEmpty
              ? SliverToBoxAdapter(
                  child: EmptyState(
                    title: 'Nothing spent in ${context.fmt.month(month)}',
                    message: 'Add what was bought and it will show up here.',
                    moment: 1.25,
                  ),
                )
              : SliverList.list(
                  children: [
                    Section(
                      title: 'Where it went',
                      child: _Categories(
                        byCategory,
                        only: only,
                        onOnly: (c) => setState(() => _only = c),
                      ),
                    ),
                    _Entries(
                      shown,
                      only: only,
                      onAll: () => setState(() => _only = null),
                    ),
                  ],
                ),
        ),
      ],
      children: [
        MonthBar(
          month,
          first: finance.months(12).first,
          last: DateTime(today.year, today.month),
          onMonth: (m) => setState(() {
            _month = m;
            _only = null;
          }),
        ),
        const SizedBox(height: 4),
        BigMoney(total),
        const SizedBox(height: 4),
        _Against(month, today: today),
      ],
    );
  }
}

/// One sentence that puts the month's figure next to the month before.
class _Against extends StatelessWidget {
  const _Against(this.month, {required this.today});

  final DateTime month;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceStore>();
    final fmt = context.fmt;
    final p = context.colors;
    final before = DateTime(month.year, month.month - 1);
    final running = month.year == today.year && month.month == today.month;
    // A month that is still going is only fair to compare with the same days of
    // the one before.
    final then = running
        ? finance
              .expenses(month: before)
              .where((e) => e.spentOn.day <= today.day)
              .fold(0, (sum, e) => sum + e.amount)
        : finance.spentIn(before);
    final gap = finance.spentIn(month) - then;
    final name = fmt.month(before);
    final when = running ? 'by this day in $name' : 'in $name';
    if (then == 0) {
      return Text('Nothing was spent $when.', style: context.type.body);
    }
    return Text.rich(
      TextSpan(
        children: [
          if (gap == 0)
            const TextSpan(text: 'The same as was spent ')
          else ...[
            TextSpan(
              text: '${fmt.money(gap.abs())} ${gap > 0 ? 'more' : 'less'}',
              style: TextStyle(color: p.ink, fontWeight: FontWeight.w600),
            ),
            const TextSpan(text: ' than was spent '),
          ],
          TextSpan(text: '$when.'),
        ],
      ),
      style: context.type.body.copyWith(color: p.inkSoft),
    );
  }
}

/// Spending by kind. Tapping one narrows the list below to it.
class _Categories extends StatelessWidget {
  const _Categories(this.items, {required this.only, required this.onOnly});

  final List<({ExpenseCategory category, int amount})> items;
  final ExpenseCategory? only;
  final ValueChanged<ExpenseCategory?> onOnly;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Tap one to see only that.', style: context.type.small),
      const SizedBox(height: 6),
      RankedBars(
        items: [for (final c in items) (c.category.label, c.amount.toDouble())],
        format: context.fmt.money,
        // The colour of money going out in the report too.
        color: context.colors.series[1],
        onTap: (i) =>
            onOnly(items[i].category == only ? null : items[i].category),
      ),
    ],
  );
}

/// What was bought, newest first, under the day it was bought on.
class _Entries extends StatelessWidget {
  const _Entries(this.entries, {required this.only, required this.onAll});

  final List<Expense> entries;
  final ExpenseCategory? only;
  final VoidCallback onAll;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final days = <DateTime, List<Expense>>{};
    for (final e in entries) {
      (days[dayOf(e.spentOn)] ??= []).add(e);
    }
    return Section(
      title: only == null ? 'What was bought' : only!.label,
      action: only == null ? null : 'Show all',
      onAction: onAll,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final day in days.entries) ...[
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 2),
              child: Text(fmt.day(day.key), style: context.type.small),
            ),
            Rows(
              indent: 58,
              children: [
                for (final e in day.value)
                  RowTile(
                    key: ValueKey(e.id),
                    leading: IconMark(
                      e.category.icon,
                      quiet: true,
                      label: e.category.label,
                    ),
                    title: e.title,
                    subtitle: e.vendor,
                    trailing: Text(
                      fmt.money(e.amount),
                      style: context.type.number,
                    ),
                    onTap: () => _open(context, e),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _open(BuildContext context, Expense e) async {
    final fmt = context.fmt;
    final delete = await showSheet<bool>(
      context,
      title: e.title,
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BigMoney(e.amount, size: 44),
          const SizedBox(height: 6),
          Facts([
            ('Paid to', e.vendor),
            ('Kind', e.category.label),
            ('Date', fmt.weekday(e.spentOn)),
            ('Added by', context.read<DirectoryStore>().nameOf(e.recordedBy)),
          ]),
          const SizedBox(height: 14),
          AppButton(
            'Delete',
            wide: true,
            kind: ButtonKind.danger,
            icon: Symbols.delete_rounded,
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );
    if (delete != true || !context.mounted) return;
    final sure = await confirm(
      context,
      title: 'Delete this entry?',
      message:
          '${e.title}, ${fmt.money(e.amount)}. It will no longer count towards '
          'spending in ${fmt.month(e.spentOn)}.',
      action: 'Delete entry',
      cancel: 'Keep it',
      danger: true,
    );
    if (!sure || !context.mounted) return;
    context.read<FinanceStore>().removeExpense(e.id);
  }
}
