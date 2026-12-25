import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'bits.dart';
import 'envelope.dart';
import 'money_pdf.dart';
import 'pay_details.dart';
import 'slip.dart';

/// Someone's own payslips. The latest stands in its envelope; the rest are
/// below.
class PayslipsPage extends StatelessWidget {
  const PayslipsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceStore>();
    context.select((SchoolClock c) => c.today);
    final me = context.watch<SessionStore>().me;
    final slips = finance.payslipsFor(me.id);
    final fmt = context.fmt;
    if (me is! Staff || slips.isEmpty) {
      return const PageFrame(
        title: 'Payslips',
        children: [
          EmptyState(
            title: 'No payslips yet',
            message: 'Your first one will be here once you have been paid.',
            moment: 1.25,
          ),
        ],
      );
    }
    // Whole months, or the rest of one that was paid in part.
    final due = [
      for (final (i, m) in finance.unpaidMonths(staffId: me.id).indexed)
        finance.payslipFor(me.id, m) == null
            ? fmt.month(m)
            : '${i == 0 ? 'The' : 'the'} rest of ${fmt.month(m)}',
    ];
    return PageFrame(
      title: 'Payslips',
      slivers: [
        PageFrame.gutter(
          context,
          sliver: SliverList.list(
            children: [
              if (due.isNotEmpty) ...[
                Note(
                  '${Fmt.list(due)} '
                  '${due.length == 1 ? 'is' : 'are'} not paid yet. '
                  '${_usually(slips)}',
                  icon: Symbols.schedule_rounded,
                ),
                const SizedBox(height: 24),
              ],
              // A new month gets its own envelope, which opens again.
              EnvelopeWithSlip(
                key: ValueKey(slips.first.month),
                slip: _Latest(me, slips.first),
              ),
              if (slips.length > 1)
                Section(
                  title: 'Earlier',
                  child: Rows(
                    indent: 58,
                    children: [
                      for (final s in slips.skip(1))
                        RowTile(
                          leading: const IconMark(
                            Symbols.request_quote_rounded,
                            quiet: true,
                          ),
                          title: fmt.month(s.month),
                          subtitle: 'Paid ${fmt.shortDate(s.paidAt)}',
                          trailing: Text(
                            fmt.money(s.net),
                            style: context.type.number,
                          ),
                          onTap: () => showPay(context, me, s, paid: true),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// When pay usually comes, going only by when it has come before.
  static String _usually(List<Payslip> slips) {
    final days = {for (final s in slips.take(4)) s.paidAt.day};
    if (slips.length < 2 || days.length > 1) {
      return 'It will be here as soon as it is.';
    }
    final day = days.first;
    final end = switch (day) {
      11 || 12 || 13 => 'th',
      _ => switch (day % 10) {
        1 => 'st',
        2 => 'nd',
        3 => 'rd',
        _ => 'th',
      },
    };
    return 'The last ${slips.take(4).length} were paid on the $day$end.';
  }
}

/// The newest payslip. Opens where it stands to show how it adds up.
class _Latest extends StatefulWidget {
  const _Latest(this.me, this.slip);

  final Staff me;
  final Payslip slip;

  @override
  State<_Latest> createState() => _LatestState();
}

class _LatestState extends State<_Latest> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => PaperInk(
    builder: (context, sheet) {
      final type = context.type;
      final fmt = context.fmt;
      final slip = widget.slip;
      final p = context.colors;
      // Deeper than on a page: at night the paper is dim.
      final link = Color.lerp(p.accent, p.ink, .25)!;
      return DecoratedBox(
        decoration: BoxDecoration(
          color: sheet,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(Corners.tile),
          ),
          border: Border.all(color: p.line),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            20,
            18,
            20,
            EnvelopeWithSlip.hidden + 6,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Pressable(
                onTap: () => setState(() => _open = !_open),
                dip: .985,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(fmt.month(slip.month), style: type.title),
                    Text('Paid ${fmt.weekday(slip.paidAt)}', style: type.small),
                    const SizedBox(height: 10),
                    Text('Net pay', style: type.small),
                    BigMoney(slip.net, size: 46),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            _open ? 'Show less' : 'See how it adds up',
                            style: type.label.copyWith(
                              color: link,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        AnimatedRotation(
                          turns: _open ? .5 : 0,
                          duration: context.motion(Motion.base),
                          child: Icon(Symbols.expand_more_rounded, color: link),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Unfold(
                open: _open,
                child: Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      PayBreakdown(widget.me, slip),
                      const SizedBox(height: 16),
                      AppButton(
                        'Share as PDF',
                        wide: true,
                        kind: ButtonKind.soft,
                        icon: Symbols.ios_share_rounded,
                        onPressed: () => sharePayslip(context, widget.me, slip),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
