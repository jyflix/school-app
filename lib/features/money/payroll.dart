import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'bits.dart';
import 'envelope.dart';
import 'pay_details.dart';
import 'pay_run.dart';

/// Who is paid for a month and how much it comes to. Opens on the oldest month
/// with anyone still to be paid, so that none is missed. Paying everyone sends
/// an envelope down the list.
class PayrollPage extends StatefulWidget {
  const PayrollPage({super.key});

  @override
  State<PayrollPage> createState() => _PayrollPageState();
}

class _PayrollPageState extends State<PayrollPage>
    with SingleTickerProviderStateMixin {
  late final PayRun _run = PayRun(this);
  DateTime? _month;

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  void _pay(DateTime month) {
    final paid = context.read<FinanceStore>().runPayroll(month);
    setState(() {
      // Stays here to show it, although another month may be waiting.
      _month = month;
      _run.begin(paid, calm: context.calm);
    });
    if (context.calm) return;
    // Measured after this frame, once the page has settled into its new state.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _run.start(context, row: PayRow.heightIn(context));
    });
  }

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceStore>();
    final directory = context.watch<DirectoryStore>();
    final today = context.select((SchoolClock c) => c.today);
    final thisMonth = DateTime(today.year, today.month);
    final month = _month ?? finance.unpaidMonths().firstOrNull ?? thisMonth;

    final waiting = finance.unpaidStaff(month);
    // Not of someone who was paid for a part and is waiting for the rest.
    final slips = {
      for (final p in finance.payslipsIn(month))
        if (!waiting.any((s) => s.id == p.staffId)) p.staffId: p,
    };
    final people = [
      for (final s in waiting)
        (staff: s, slip: finance.preview(s, month), paid: false),
      // Whoever was paid just now keeps their place, so the envelope can find
      // them.
      for (final s in directory.people.whereType<Staff>())
        if (slips[s.id] case final slip? when _run.isNew(s.id))
          (staff: s, slip: slip, paid: true),
      for (final s in directory.people.whereType<Staff>())
        if (slips[s.id] case final slip? when !_run.isNew(s.id))
          (staff: s, slip: slip, paid: true),
    ];
    return Stack(
      key: _run.page,
      children: [
        PageFrame(
          title: 'Payroll',
          controller: _run.scroll,
          bottom: _run.hasRun
              ? PayRunStrip(_run, month: month)
              : waiting.isEmpty
              ? null
              : MoneySlide(
                  'Slide to pay ${Fmt.count(waiting.length, 'person', 'people')}',
                  onDone: () => _pay(month),
                ),
          slivers: [
            SliverToBoxAdapter(child: SizedBox(key: _run.listTop)),
            PageFrame.gutter(
              context,
              sliver: people.isEmpty
                  ? SliverToBoxAdapter(
                      child: EmptyState(
                        title: 'Nobody was paid',
                        message:
                            'There are no payslips for '
                            '${context.fmt.month(month)}.',
                        moment: 1.25,
                      ),
                    )
                  : SliverFixedExtentList.builder(
                      itemExtent: PayRow.heightIn(context),
                      itemCount: people.length,
                      itemBuilder: (context, i) {
                        final person = people[i];
                        return PayRow(
                          person.staff,
                          person.slip,
                          key: ValueKey(person.staff.id),
                          paid: person.paid,
                          // Ticked only once the envelope has been past.
                          reached: _run.isNew(person.staff.id)
                              ? _run.passed
                              : null,
                          index: i,
                          onTap: () => showPay(
                            context,
                            person.staff,
                            person.slip,
                            paid: person.paid,
                          ),
                        );
                      },
                    ),
            ),
          ],
          children: [
            ListenableBuilder(
              listenable: _run.landed,
              builder: (context, _) => MonthBar(
                month,
                first: finance.firstPayMonth,
                last: thisMonth,
                onMonth: _run.isRunning
                    ? null
                    : (m) => setState(() {
                        _month = m;
                        _run.clear();
                      }),
              ),
            ),
            const SizedBox(height: 4),
            if (people.isNotEmpty)
              ListenableBuilder(
                listenable: Listenable.merge([_run.passed, _run.landed]),
                builder: (context, _) => _Total(
                  waiting: waiting.length,
                  slips: [
                    for (final p in people)
                      if (waiting.isEmpty || !p.paid) p.slip,
                  ],
                  month: month,
                  run: _run.isRunning ? _run : null,
                ),
              ),
            const SizedBox(height: 20),
          ],
        ),
        PayRunner(_run),
      ],
    );
  }
}

/// What the month comes to.
class _Total extends StatelessWidget {
  const _Total({
    required this.waiting,
    required this.slips,
    required this.month,
    required this.run,
  });

  /// How many people are still to be paid.
  final int waiting;

  /// The payslips the total is made of: those still to pay, else all of them.
  final List<Payslip> slips;
  final DateTime month;

  /// The envelope on its way, if there is one. The total then counts up with it.
  final PayRun? run;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final type = context.type;
    final run = this.run;
    final people = Fmt.count(
      run?.count ?? (waiting > 0 ? waiting : slips.length),
      'person',
      'people',
    );
    final gross = slips.fold(0, (sum, s) => sum + s.gross);
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            run != null
                ? 'Paying $people'
                : waiting > 0
                ? 'Still to pay $people'
                : 'Paid out to $people',
            style: type.small,
          ),
          BigMoney(
            run?.paidTo(run.passed.value) ??
                slips.fold(0, (sum, s) => sum + s.net),
            size: 50,
          ),
          const SizedBox(height: 2),
          Text('${fmt.money(gross)} before deductions', style: type.small),
          const SizedBox(height: 8),
          run != null
              ? StatusLine(
                  '${run.passed.value} of $people paid',
                  icon: Symbols.schedule_rounded,
                )
              : _state(fmt),
        ],
      ),
    );
  }

  Widget _state(Fmt fmt) {
    if (waiting > 0) {
      final over = !DateTime(month.year, month.month + 1).isAfter(fmt.now);
      return StatusLine(
        over
            ? '${fmt.month(month)} is over and not paid yet'
            : '${fmt.month(month)} is not paid yet',
        icon: over ? Symbols.warning_rounded : Symbols.schedule_rounded,
        tone: over ? Tone.warn : Tone.plain,
      );
    }
    final days = {for (final s in slips) dayOf(s.paidAt)};
    return StatusLine(
      days.length == 1
          ? 'Paid ${fmt.dayInline(days.first)}'
          : 'Everyone is paid',
      icon: Symbols.check_circle_rounded,
      tone: Tone.good,
    );
  }
}

/// One person on the payroll. Every row is the same height, so the envelope
/// knows where each one is.
class PayRow extends StatelessWidget {
  const PayRow(
    this.staff,
    this.slip, {
    super.key,
    required this.paid,
    required this.reached,
    required this.index,
    required this.onTap,
  });

  final Staff staff;
  final Payslip slip;
  final bool paid;

  /// How many rows the envelope has passed. Null when it is not running past
  /// this one.
  final ValueNotifier<int>? reached;
  final int index;
  final VoidCallback onTap;

  static double heightIn(BuildContext context) =>
      24 + MediaQuery.textScalerOf(context).scale(44);

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final amount = context.fmt.money(slip.net);
    final roomy = textRoom(context) > 330;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: p.line)),
      ),
      child: Pressable(
        onTap: onTap,
        dip: .985,
        child: Row(
          children: [
            Avatar(staff),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    staff.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type.row,
                  ),
                  Text(
                    roomy
                        ? cameOrWent(staff, slip.month, context.fmt) ??
                              staff.title
                        : amount,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type.small,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (roomy) ...[
              Text(amount, style: type.number),
              const SizedBox(width: 14),
            ],
            if (reached case final reached?)
              ValueListenableBuilder(
                valueListenable: reached,
                builder: (context, passed, _) => SlipMark(paid: passed > index),
              )
            else
              SlipMark(paid: paid),
          ],
        ),
      ),
    );
  }
}
