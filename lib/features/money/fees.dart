import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/child_switch.dart';
import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'bill.dart';
import 'bits.dart';
import 'pay_sheet.dart';
import 'slip.dart';

/// What a family still has to pay for one child, and what it has paid. The bills
/// of a child who has left are here whichever child is chosen, since they can no
/// longer be chosen themselves.
class FeesPage extends StatelessWidget {
  const FeesPage({super.key, this.studentId});

  /// The child that news was about.
  final String? studentId;

  @override
  Widget build(BuildContext context) => StudentScope(
    id: studentId,
    title: 'Fees',
    otherwise: (context) =>
        _page(context, context.watch<SessionStore>().focusStudent),
    builder: _page,
  );

  Widget _page(BuildContext context, Student child) {
    final finance = context.watch<FinanceStore>();
    final directory = context.watch<DirectoryStore>();
    final session = context.watch<SessionStore>();
    context.select((SchoolClock c) => c.today);
    final gone = [
      for (final s in directory.people.whereType<Student>())
        if (!s.active && s.guardianIds.contains(session.me.id)) s.id,
    ];
    final bills = [
      for (final i in finance.invoices())
        if (i.studentId == child.id || gone.contains(i.studentId)) i,
    ];
    String? whose(Invoice i) => i.studentId == child.id
        ? null
        : 'For ${directory.student(i.studentId).firstName}';
    final unpaid = [
      for (final i in bills)
        if (!i.isPaid) i,
    ];
    final paid = [
      for (final i in bills.reversed)
        if (i.isPaid) i,
    ];
    final toPay = unpaid.isEmpty
        ? EmptyState(
            title: 'All paid',
            message: 'A new bill for ${child.firstName} will show up here.',
            compact: true,
          )
        : Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                for (final (n, i) in unpaid.indexed)
                  _BillSlip(
                    i,
                    key: ValueKey(i.id),
                    next: n == 0,
                    whose: whose(i),
                  ),
              ],
            ),
          );
    return PageFrame(
      title: 'Fees',
      children: slideToChild(child, [
        const ChildSwitch(),
        _Owed(unpaid),
        KeyedSubtree(
          // Stays the same widget when the page has finished moving in, or the
          // bars would fill up a second time.
          key: GlobalObjectKey(context),
          child: Resize(duration: Motion.slow, child: toPay),
        ),
        if (paid.isNotEmpty)
          Section(
            title: 'Paid',
            child: Rows(
              indent: 58,
              children: [for (final i in paid) _PaidRow(i, whose: whose(i))],
            ),
          ),
      ]),
    );
  }
}

/// The figure the page is about.
class _Owed extends StatelessWidget {
  const _Owed(this.unpaid);

  /// Soonest due first.
  final List<Invoice> unpaid;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final fmt = context.fmt;
    final first = unpaid.firstOrNull;
    final late = first == null ? 0 : daysBetween(first.dueOn, fmt.now);
    final part = unpaid.length == 1 ? '' : 'of it ';
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Left to pay', style: context.type.small),
          BigMoney(unpaid.fold(0, (sum, i) => sum + i.balance)),
          const SizedBox(height: 2),
          if (first == null)
            const StatusLine(
              'Nothing is due',
              icon: Symbols.check_circle_rounded,
              tone: Tone.good,
            )
          else
            Text(
              late > 0
                  ? '${fmt.money(first.balance)} ${part}is '
                        '${Fmt.count(late, 'day')} late.'
                  : '${fmt.money(first.balance)} ${part}is due '
                        '${fmt.dayInline(first.dueOn)}.',
              style: context.type.body.copyWith(
                color: late > 0 ? p.badText : p.inkSoft,
              ),
            ),
        ],
      ),
    );
  }
}

/// A bill waiting to be paid.
class _BillSlip extends StatelessWidget {
  const _BillSlip(
    this.bill, {
    super.key,
    required this.next,
    required this.whose,
  });

  final Invoice bill;

  /// Whether it is the first to fall due. Only that one gets the loud button.
  final bool next;

  /// `For Maya`, when it is not for the child the page is about.
  final String? whose;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final fmt = context.fmt;
    final amount = Text(
      fmt.money(bill.balance),
      style: type.number.copyWith(fontSize: 22),
    );
    return TornPaper(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      radius: Corners.tile,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Pressable(
            onTap: () => context.push<void>(BillPage(bill.id)),
            dip: .985,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 3,
                      children: [
                        Text(bill.title, style: type.heading),
                        if (whose case final whose?)
                          Text(whose, style: type.small),
                        StatusLine.bill(bill, fmt),
                        if (context.cramped) amount,
                      ],
                    ),
                  ),
                  if (!context.cramped) ...[const SizedBox(width: 12), amount],
                  const SizedBox(width: 2),
                  Icon(
                    Symbols.chevron_right_rounded,
                    size: 22,
                    color: context.colors.inkFaint,
                  ),
                ],
              ),
            ),
          ),
          if (bill.paid > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 6),
              child: PaidShare(bill),
            ),
          const SizedBox(height: 8),
          AppButton(
            'Pay ${fmt.money(bill.balance)}',
            wide: true,
            kind: next ? ButtonKind.primary : ButtonKind.soft,
            onPressed: () => showPaySheet(context, bill.id),
          ),
        ],
      ),
    );
  }
}

/// How much of a part-paid bill has come in.
class PaidShare extends StatelessWidget {
  const PaidShare(this.bill, {super.key});

  final Invoice bill;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 7,
    children: [
      ExcludeSemantics(child: ProgressLine(bill.paid / bill.total, height: 7)),
      Text(
        '${context.fmt.money(bill.paid)} of ${context.fmt.money(bill.total)} '
        'is paid',
        style: context.type.small,
      ),
    ],
  );
}

class _PaidRow extends StatelessWidget {
  const _PaidRow(this.bill, {required this.whose});

  final Invoice bill;

  /// As for a [_BillSlip].
  final String? whose;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final last = context
        .read<FinanceStore>()
        .payments(invoiceId: bill.id)
        .firstOrNull;
    return RowTile(
      leading: const IconMark(Symbols.receipt_long_rounded, quiet: true),
      title: bill.title,
      subtitle: [
        ?whose,
        last == null
            ? 'Paid'
            : 'Paid ${fmt.dayInline(last.paidAt)}, ${last.method.label}',
        if (bill.writtenOff > 0) '${fmt.money(bill.writtenOff)} written off',
      ].join('. '),
      trailing: Text(fmt.money(bill.paid), style: context.type.number),
      onTap: () => context.push<void>(BillPage(bill.id)),
    );
  }
}
