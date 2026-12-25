import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'bits.dart';
import 'invoices.dart';

/// Six months of money in and out, for whoever has to explain it.
class FinanceReportPage extends StatelessWidget {
  const FinanceReportPage({super.key});

  @override
  Widget build(BuildContext context) {
    context.select((SchoolClock c) => c.today);
    final months = [
      for (final m in context.watch<FinanceStore>().months(6))
        _Month.of(context, m),
    ];
    return PageFrame(
      title: 'Money report',
      subtitle:
          'Since ${context.fmt.month(months.first.date).split(' ').first}, '
          '${months.length} months',
      // Built as they are scrolled to, so each chart draws itself when someone
      // gets there.
      slivers: [
        PageFrame.gutter(
          context,
          sliver: SliverList.list(
            children: [
              _Lead(months),
              const SizedBox(height: 26),
              _InAndOut(months),
              const SizedBox(height: 34),
              _LeftOver(months),
              const SizedBox(height: 4),
              _WhereItWent(months),
              const _Collected(),
              const _Owing(),
            ],
          ),
        ),
      ],
    );
  }
}

/// What came in and went out in one month.
class _Month {
  const _Month(
    this.date,
    this.label,
    this.name,
    this.fees,
    this.spent,
    this.pay,
  );

  factory _Month.of(BuildContext context, DateTime month) {
    final finance = context.read<FinanceStore>();
    final name = context.fmt.month(month).split(' ').first;
    return _Month(
      month,
      name.substring(0, 3),
      name,
      finance.collectedIn(month),
      finance.spentIn(month),
      finance.payrollIn(month),
    );
  }

  final DateTime date;
  final String label;
  final String name;
  final int fees;
  final int spent;
  final int pay;

  int get out => spent + pay;
  int get left => fees - out;
}

class _Lead extends StatelessWidget {
  const _Lead(this.months);

  final List<_Month> months;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final p = context.colors;
    final came = months.fold(0, (sum, m) => sum + m.fees);
    final went = months.fold(0, (sum, m) => sum + m.out);
    final finance = context.watch<FinanceStore>();
    final unpaid = finance.unpaidMonths();
    final due = [
      for (final m in unpaid)
        for (final s in finance.unpaidStaff(m)) finance.preview(s, m).gross,
    ].fold(0, (sum, pay) => sum + pay);
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            came >= went ? 'Left over' : 'Short by',
            style: context.type.small,
          ),
          BigMoney((came - went).abs()),
          const SizedBox(height: 4),
          Text(
            '${fmt.money(came)} came in and ${fmt.money(went)} went out.'
            '${due == 0 ? '' : ' Pay for ${Fmt.list([for (final m in unpaid) fmt.month(m).split(' ').first])}, ${fmt.money(due)}, '
                      'has not gone out yet.'}',
            style: context.type.body.copyWith(color: p.inkSoft),
          ),
        ],
      ),
    );
  }
}

class _InAndOut extends StatelessWidget {
  const _InAndOut(this.months);

  final List<_Month> months;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final ahead = months.where((m) => m.left >= 0).length;
    final series = [
      ChartSeries('In', [for (final m in months) m.fees.toDouble()]),
      ChartSeries('Out', [for (final m in months) m.out.toDouble()]),
    ];
    final labels = [for (final m in months) m.label];
    return ChartFrame(
      title: 'In and out',
      subtitle:
          'More came in than went out in $ahead of ${months.length} months.',
      labels: labels,
      series: series,
      format: fmt.money,
      child: BarChart(
        labels: labels,
        series: series,
        format: fmt.money,
        axisFormat: fmt.moneyShort,
      ),
    );
  }
}

class _LeftOver extends StatelessWidget {
  const _LeftOver(this.months);

  final List<_Month> months;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final series = [
      ChartSeries('Left', [
        for (final m in months) m.left.toDouble(),
      ], color: context.colors.series[2]),
    ];
    final labels = [for (final m in months) m.label];
    final worst = months.reduce((a, b) => a.left <= b.left ? a : b);
    final best = months.reduce((a, b) => a.left >= b.left ? a : b);
    return ChartFrame(
      title: 'Left each month',
      subtitle: worst.left < 0
          ? 'In ${worst.name}, ${fmt.money(-worst.left)} more went out than '
                'came in.'
          : '${best.name} left the most, ${fmt.money(best.left)}.',
      labels: labels,
      series: series,
      format: fmt.money,
      child: BarChart(
        labels: labels,
        series: series,
        format: fmt.money,
        axisFormat: fmt.moneyShort,
        height: 180,
      ),
    );
  }
}

class _WhereItWent extends StatelessWidget {
  const _WhereItWent(this.months);

  final List<_Month> months;

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceStore>();
    final fmt = context.fmt;
    final pay = months.fold(0, (sum, m) => sum + m.pay);
    final out = months.fold(0, (sum, m) => sum + m.out);
    final totals = <ExpenseCategory, int>{};
    for (final m in months) {
      for (final c in finance.byCategory(month: m.date)) {
        totals[c.category] = (totals[c.category] ?? 0) + c.amount;
      }
    }
    final ranked = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Section(
      title: 'Where it went',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            out == 0
                ? 'Nothing has gone out yet.'
                : '${Fmt.percent(pay / out)} of it was staff pay, '
                      '${fmt.money(pay)}. The other ${fmt.money(out - pay)}:',
            style: context.type.small,
          ),
          const SizedBox(height: 8),
          RankedBars(
            items: [for (final e in ranked) (e.key.label, e.value.toDouble())],
            format: fmt.money,
            // The colour money going out has in the chart above.
            color: context.colors.series[1],
          ),
        ],
      ),
    );
  }
}

class _Collected extends StatelessWidget {
  const _Collected();

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceStore>();
    final fmt = context.fmt;
    final start = context.select((AttendanceStore a) => a.termStart);
    final term = context.select((DirectoryStore d) => d.info.term);
    final (:billed, :paid) = finance.billedSince(start);
    final share = billed == 0 ? 0.0 : paid / billed;
    return Section(
      title: 'Fees collected',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${fmt.money(paid)} of the ${fmt.money(billed)} billed in $term '
            'has come in.',
            style: context.type.small,
          ),
          const SizedBox(height: 14),
          Center(
            child: SunMeter(
              share,
              width: 210,
              label: '${Fmt.percent(share)} of fees collected',
              child: Text(
                Fmt.percent(share),
                textScaler: TextScaler.noScaling,
                style: context.type.figure,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The classes with the most still to pay. The accountant can go straight to
/// their bills.
class _Owing extends StatelessWidget {
  const _Owing();

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceStore>();
    final fmt = context.fmt;
    final office = context.watch<SessionStore>().role == Role.accountant;
    final owed = [
      for (final c in context.watch<DirectoryStore>().classes)
        (
          id: c.id,
          label: c.label,
          cents: finance
              .invoices(classId: c.id)
              .fold(0, (sum, i) => sum + (i.isPaid ? 0 : i.balance)),
        ),
    ]..sort((a, b) => b.cents.compareTo(a.cents));
    final top = owed.where((c) => c.cents > 0).take(5).toList();
    if (top.isEmpty) return const SizedBox.shrink();
    return Section(
      title: 'Still to pay, by class',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${top.first.label} has the most to come, '
            '${fmt.money(top.first.cents)} of ${fmt.money(finance.outstanding)}.'
            '${office ? ' Tap a class to see its bills.' : ''}',
            style: context.type.small,
          ),
          const SizedBox(height: 8),
          RankedBars(
            items: [for (final c in top) (c.label, c.cents.toDouble())],
            format: fmt.money,
            onTap: office
                ? (i) => context.push<void>(InvoicesPage(search: top[i].id))
                : null,
          ),
        ],
      ),
    );
  }
}
