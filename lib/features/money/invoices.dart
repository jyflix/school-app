import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'bill.dart';
import 'bits.dart';
import 'new_bill.dart';

/// Every bill the school has sent, for the accountant: how much has come in, who
/// is late, and a way to remind several families at once.
class InvoicesPage extends StatefulWidget {
  const InvoicesPage({super.key, this.search = ''});

  /// What the search box starts with, such as a class.
  final String search;

  @override
  State<InvoicesPage> createState() => _InvoicesPageState();
}

class _InvoicesPageState extends State<InvoicesPage> {
  late final _search = TextEditingController(text: widget.search);

  /// Which bills are on show. Null is every one still to be paid, which is what
  /// a link to someone's bills is after.
  late InvoiceState? _filter = widget.search.isNotEmpty
      ? null
      : context.read<FinanceStore>().overdue.isEmpty
      ? InvoiceState.due
      : InvoiceState.overdue;

  /// Bills ticked to be reminded together, or null when nobody is choosing.
  Set<String>? _picked;

  static const _filters = <(InvoiceState?, String)>[
    (null, 'Unpaid'),
    (InvoiceState.overdue, 'Overdue'),
    (InvoiceState.due, 'Due'),
    (InvoiceState.partial, 'Part paid'),
    (InvoiceState.paid, 'Paid'),
  ];

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(Invoice bill, DirectoryStore directory) {
    final q = _search.text.trim().toLowerCase();
    if (q.isEmpty) return true;
    final student = directory.student(bill.studentId);
    return student.name.toLowerCase().contains(q) ||
        student.classId.toLowerCase().startsWith(q) ||
        bill.title.toLowerCase().contains(q);
  }

  void _toggle(String id) => setState(() {
    final next = {...?_picked};
    if (!next.remove(id)) next.add(id);
    _picked = next;
  });

  void _remind(List<Invoice> bills) {
    Haptic.success(context);
    context.read<FinanceStore>().remind([for (final b in bills) b.id]);
    setState(() => _picked = null);
    Toast.show(context, '${Fmt.count(bills.length, 'reminder')} sent');
  }

  Future<void> _newBill() async {
    final title = await context.push<String>(const NewBillPage());
    if (title == null || !mounted) return;
    // Show what has just gone out.
    setState(() {
      _picked = null;
      _search.text = title;
      _filter = InvoiceState.due;
    });
  }

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceStore>();
    final directory = context.watch<DirectoryStore>();
    context.select((SchoolClock c) => c.today);
    final byState = {for (final (s, _) in _filters) s: <Invoice>[]};
    for (final bill in finance.invoices()) {
      if (!_matches(bill, directory)) continue;
      byState[finance.stateOf(bill)]!.add(bill);
      if (!bill.isPaid) byState[null]!.add(bill);
    }
    var shown = byState[_filter]!;
    if (_filter == InvoiceState.paid) shown = shown.reversed.toList();
    final picked = _picked;
    final chosen = [
      for (final b in shown)
        if (picked?.contains(b.id) ?? false) b,
    ];
    // Nobody is reminded of the same bill twice in a day.
    final fresh = [
      for (final b in chosen)
        if (finance.canRemind(b)) b,
    ];
    final parents = {
      for (final b in fresh) ...directory.guardiansOf(b.studentId),
    }.length;
    final canRemind = _filter != InvoiceState.paid && shown.isNotEmpty;

    return PageFrame(
      title: 'Fees',
      pinned: SearchField(
        hint: 'Student, class or bill',
        controller: _search,
        onChanged: (_) => setState(() {}),
      ),
      actions: [
        if (picked != null)
          AppButton(
            'Cancel',
            small: true,
            kind: ButtonKind.plain,
            onPressed: () => setState(() => _picked = null),
          )
        else if (canRemind)
          RoundButton(
            icon: Symbols.checklist_rounded,
            label: 'Choose several',
            onTap: () => setState(() => _picked = {}),
          ),
      ],
      floating: picked == null
          ? FloatingAction(
              'New bill',
              icon: Symbols.add_rounded,
              onTap: _newBill,
            )
          : null,
      bottom: picked == null
          ? null
          : ButtonPair(
              even: false,
              quiet: AppButton(
                chosen.length == shown.length ? 'Choose none' : 'Choose all',
                kind: ButtonKind.soft,
                onPressed: () => setState(
                  () => _picked = chosen.length == shown.length
                      ? {}
                      : {for (final b in shown) b.id},
                ),
              ),
              main: AppButton(
                chosen.isEmpty
                    ? 'Remind'
                    : fresh.isNotEmpty
                    ? 'Remind ${Fmt.count(parents, 'parent')}'
                    : chosen.any(finance.wasReminded)
                    ? 'Reminded today'
                    : 'They cannot sign in',
                wide: true,
                onPressed: fresh.isEmpty ? null : () => _remind(fresh),
              ),
            ),
      slivers: [
        FreshSliver(
          value: _filter,
          sliver: PageFrame.gutter(
            context,
            sliver: SliverList.separated(
              itemCount: shown.length,
              separatorBuilder: (context, _) =>
                  Divider(indent: 58, height: 1, color: context.colors.line),
              itemBuilder: (context, i) {
                final bill = shown[i];
                return _BillRow(
                  bill,
                  key: ValueKey(bill.id),
                  picked: picked?.contains(bill.id),
                  onTap: () => picked == null
                      ? context.push<void>(BillPage(bill.id))
                      : _toggle(bill.id),
                  onLongPress: bill.isPaid ? null : () => _toggle(bill.id),
                );
              },
            ),
          ),
        ),
      ],
      children: [
        const TermTotals(),
        const SizedBox(height: 22),
        Choices(
          options: [
            for (final (s, text) in _filters)
              (s, '$text ${byState[s]!.length}'),
          ],
          value: _filter,
          onChanged: (s) => setState(() {
            _filter = s;
            if (_picked != null) {
              _picked = s == InvoiceState.paid ? null : {};
            }
          }),
        ),
        const SizedBox(height: 10),
        if (shown.isEmpty) _nothing(),
      ],
    );
  }

  Widget _nothing() {
    final searching = _search.text.trim().isNotEmpty;
    final name = _filters.firstWhere((f) => f.$1 == _filter).$2.toLowerCase();
    return EmptyState(
      title: searching ? 'Nothing found' : 'Nothing $name',
      message: searching
          ? 'No $name bill matches "${_search.text.trim()}". Try another '
                'filter, or part of a name.'
          : switch (_filter) {
              null => 'Every bill sent so far has been paid.',
              InvoiceState.overdue => 'Every bill due so far has been paid.',
              InvoiceState.due => 'New bills show up here until they are paid.',
              InvoiceState.partial => 'Bills paid in parts show up here.',
              InvoiceState.paid => 'Bills show up here once they are paid.',
            },
      compact: true,
    );
  }
}

/// How much of what was billed this term has come in.
class TermTotals extends StatelessWidget {
  const TermTotals({super.key});

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceStore>();
    final start = context.select((AttendanceStore a) => a.termStart);
    final term = context.select((DirectoryStore d) => d.info.term);
    final fmt = context.fmt;
    final type = context.type;
    final p = context.colors;
    final (:billed, :paid) = finance.billedSince(start);
    final share = billed == 0 ? 0.0 : paid / billed;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Collected in $term', style: type.small),
          BigMoney(paid, size: 46),
          const SizedBox(height: 12),
          ExcludeSemantics(child: _ShareTrack(share)),
          const SizedBox(height: 9),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text:
                      '${Fmt.percent(share)} of ${fmt.money(billed)} billed. ',
                ),
                TextSpan(
                  text: '${fmt.money(billed - paid)} still to come.',
                  style: TextStyle(color: p.ink, fontWeight: FontWeight.w600),
                ),
              ],
            ),
            style: type.small,
          ),
        ],
      ),
    );
  }
}

/// One thick bar that slides to a new share when money comes in.
class _ShareTrack extends StatelessWidget {
  const _ShareTrack(this.share);

  final double share;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Container(
      height: 26,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.wash,
        borderRadius: BorderRadius.circular(13),
      ),
      child: AnimatedFractionallySizedBox(
        duration: context.motion(Motion.scene),
        curve: Motion.enter,
        alignment: AlignmentDirectional.centerStart,
        widthFactor: share.clamp(.04, 1),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: p.accent,
            borderRadius: BorderRadius.circular(9),
          ),
        ),
      ),
    );
  }
}

class _BillRow extends StatelessWidget {
  const _BillRow(
    this.bill, {
    super.key,
    required this.picked,
    required this.onTap,
    required this.onLongPress,
  });

  final Invoice bill;

  /// Whether it is ticked, or null when nobody is choosing.
  final bool? picked;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final type = context.type;
    final student = context.read<DirectoryStore>().student(bill.studentId);
    return RowTile(
      leading: PickMark(picked: picked, child: Avatar(student)),
      title: '${student.name}, ${student.active ? student.classId : 'left'}',
      subtitleWidget: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(bill.title, style: type.small),
          StatusLine.bill(bill, fmt),
        ],
      ),
      trailing: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            fmt.money(bill.isPaid ? bill.paid : bill.balance),
            style: type.number,
          ),
          if (bill.remindedAt case final at? when !bill.isPaid)
            Text(
              sameDay(at, fmt.now)
                  ? 'Reminded'
                  : 'Reminded\n${fmt.shortDate(at)}',
              textAlign: TextAlign.end,
              style: type.caption,
            ),
        ],
      ),
      onTap: onTap,
      onLongPress: onLongPress,
    );
  }
}

/// Turns the picture at the start of a row into a tick box while several rows
/// are being chosen.
class PickMark extends StatelessWidget {
  const PickMark({super.key, required this.picked, required this.child});

  /// Null shows [child].
  final bool? picked;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final on = picked ?? false;
    return SizedBox.square(
      dimension: 44,
      child: AnimatedSwitcher(
        duration: context.motion(Motion.base),
        switchInCurve: Motion.pop,
        transitionBuilder: (child, t) =>
            ScaleTransition(scale: t, child: child),
        child: picked == null
            ? child
            : Semantics(
                key: const ValueKey('box'),
                checked: on,
                child: AnimatedContainer(
                  duration: context.motion(Motion.base),
                  margin: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: on ? p.accent : null,
                    border: Border.all(
                      color: on ? p.accent : p.inkFaint,
                      width: 2,
                    ),
                  ),
                  child: on
                      ? DrawnTick(color: p.onAccent, size: 24, width: 3)
                      : null,
                ),
              ),
      ),
    );
  }
}
