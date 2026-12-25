import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../app/today_frame.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'bill.dart';
import 'bits.dart';

/// The accountant's day: what has come in, what is late, and who is still to be
/// paid.
class AccountantToday extends StatelessWidget {
  const AccountantToday({super.key});

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceStore>();
    context.select((SchoolClock c) => c.today);
    final late = finance.overdue;
    final due = finance.unpaidMonths().firstOrNull;
    return TodayFrame(
      momentAt: (minute) => bellMoment(context, minute),
      children: [
        const SizedBox(height: 22),
        const _Figures(),
        if (late.isNotEmpty) _Late(late),
        if (due != null) _Payday(due),
        const _CameIn(),
      ],
    );
  }
}

/// In today, and still owed.
class _Figures extends StatelessWidget {
  const _Figures();

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceStore>();
    final today = context.select((SchoolClock c) => c.today);
    final fmt = context.fmt;
    final payments = finance
        .payments()
        .where((p) => sameDay(p.paidAt, today))
        .length;
    final late = finance.overdue.fold(0, (sum, i) => sum + i.balance);
    return StatRow(
      children: [
        Stat(
          label: 'In today',
          value: fmt.money(finance.collectedOn(today)),
          detail: payments == 0
              ? 'No payments yet'
              : Fmt.count(payments, 'payment'),
          tone: payments == 0 ? Tone.plain : Tone.good,
        ),
        Stat(
          label: 'Still owed',
          value: fmt.money(finance.outstanding),
          detail: late == 0 ? 'Nothing is late' : '${fmt.money(late)} is late',
          tone: late == 0 ? Tone.good : Tone.bad,
          onTap: () => context.open(Feature.invoices),
        ),
      ],
    );
  }
}

/// Bills past their date, and one button to remind everyone behind them.
class _Late extends StatelessWidget {
  const _Late(this.bills);

  final List<Invoice> bills;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final finance = context.read<FinanceStore>();
    final directory = context.watch<DirectoryStore>();
    final quiet = [
      for (final b in bills)
        if (finance.canRemind(b)) b,
    ];
    final parents = {
      for (final b in quiet) ...directory.guardiansOf(b.studentId),
    }.length;
    final reached = bills.where(finance.wasReminded).length;
    return Section(
      title: '${Fmt.count(bills.length, 'bill')} overdue',
      action: 'All fees',
      onAction: () => context.open(Feature.invoices),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Rows(
            indent: 58,
            children: [
              for (final b in bills.take(3))
                RowTile(
                  leading: Avatar(directory.find(b.studentId)),
                  title:
                      '${directory.nameOf(b.studentId)}'
                      '${directory.student(b.studentId).active ? '' : ', left'}',
                  subtitleWidget: StatusLine.bill(b, fmt),
                  trailing: Text(
                    fmt.money(b.balance),
                    style: context.type.number,
                  ),
                  onTap: () => context.push<void>(BillPage(b.id)),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Swap(
            value: quiet.isEmpty,
            alignment: Alignment.center,
            child: quiet.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    child: reached == 0
                        ? const StatusLine(
                            'These families have left, so call them',
                            icon: Symbols.call_rounded,
                          )
                        : StatusLine(
                            reached == bills.length
                                ? 'Everyone was reminded today'
                                : 'Everyone who can sign in was reminded today',
                            icon: Symbols.check_circle_rounded,
                            tone: Tone.good,
                          ),
                  )
                : AppButton(
                    'Remind ${Fmt.count(parents, 'parent')}',
                    wide: true,
                    icon: Symbols.notifications_active_rounded,
                    onPressed: () {
                      Haptic.success(context);
                      finance.remind([for (final b in quiet) b.id]);
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// The oldest month anyone is still to be paid for.
class _Payday extends StatelessWidget {
  const _Payday(this.month);

  final DateTime month;

  @override
  Widget build(BuildContext context) {
    final finance = context.read<FinanceStore>();
    final fmt = context.fmt;
    final waiting = finance.unpaidStaff(month);
    final net = waiting.fold(
      0,
      (sum, s) => sum + finance.preview(s, month).net,
    );
    final over = !DateTime(month.year, month.month + 1).isAfter(fmt.now);
    return Section(
      title: '${fmt.month(month)} pay',
      child: RowTile(
        leading: IconMark(Feature.payroll.icon, quiet: true),
        title: Fmt.count(waiting.length, 'person to pay', 'people to pay'),
        subtitle: '${fmt.money(net)} in all',
        trailing: over
            ? const Tag('Late', icon: Symbols.schedule_rounded, tone: Tone.warn)
            : null,
        onTap: () => context.open(Feature.payroll),
      ),
    );
  }
}

/// Today's payments, newest first.
class _CameIn extends StatelessWidget {
  const _CameIn();

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceStore>();
    final directory = context.read<DirectoryStore>();
    final today = context.select((SchoolClock c) => c.today);
    final fmt = context.fmt;
    final all = finance.payments();
    final payments = [
      for (final p in all)
        if (sameDay(p.paidAt, today)) p,
    ];
    String about(Payment p) {
      final bill = finance.invoice(p.invoiceId)!;
      return '${bill.title}, ${directory.nameOf(bill.studentId)}';
    }

    return Section(
      title: 'Payments today',
      child: payments.isEmpty
          ? Text(
              all.isEmpty
                  ? 'They show up here as they come in.'
                  : 'None yet. The last one was '
                        '${fmt.money(all.first.amount)} '
                        'from ${directory.nameOf(all.first.paidBy)}, '
                        '${fmt.dayInline(all.first.paidAt)}.',
              style: context.type.small,
            )
          : Rows(
              indent: 58,
              children: [
                for (final p in payments.take(8))
                  RowTile(
                    key: ValueKey(p.id),
                    leading: IconMark(p.method.icon, quiet: true),
                    title: about(p),
                    subtitle: '${fmt.time(p.paidAt)}, ${p.method.label}',
                    trailing: Text(
                      fmt.money(p.amount),
                      style: context.type.number,
                    ),
                    onTap: () => context.push<void>(BillPage(p.invoiceId)),
                  ),
              ],
            ),
    );
  }
}
