import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'bits.dart';

/// What is left to spend on lunch, with a way to add to it and to look back.
class LunchWallet extends StatelessWidget {
  const LunchWallet(this.student, {super.key});

  final Student student;

  @override
  Widget build(BuildContext context) {
    final canteen = context.watch<CanteenStore>();
    final parent = context.watch<SessionStore>().role == Role.parent;
    final balance = canteen.balance(student.id);
    final low = balance < CanteenStore.lowBalance;
    final guardian = context
        .read<DirectoryStore>()
        .guardiansOf(student.id)
        .firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('In the lunch wallet', style: context.type.small),
        Row(
          children: [
            Expanded(child: BigMoney(balance, size: 38)),
            const SizedBox(width: 8),
            RoundButton(
              icon: Symbols.history_rounded,
              label: 'Wallet history',
              color: context.colors.accent,
              onTap: () => _history(context),
            ),
            if (parent) ...[
              const SizedBox(width: 6),
              AppButton(
                'Top up',
                small: true,
                kind: low ? ButtonKind.primary : ButtonKind.soft,
                icon: Symbols.add_rounded,
                onPressed: () => showTopUp(context, student),
              ),
            ],
          ],
        ),
        Unfold(
          open: low,
          child: StatusLine(
            parent || guardian == null
                ? 'Running low'
                : 'Running low. Ask ${guardian.firstName} to top it up.',
            icon: Symbols.warning_rounded,
            tone: Tone.warn,
          ),
        ),
      ],
    );
  }

  Future<void> _history(BuildContext context) => showSheet<void>(
    context,
    title: "${student.firstName}'s lunch wallet",
    builder: (context) {
      final entries = context.watch<CanteenStore>().historyFor(student.id);
      final fmt = context.fmt;
      if (entries.isEmpty) {
        return const EmptyState(
          title: 'Nothing yet',
          message: 'Top-ups and lunches will be listed here.',
          moment: 1.25,
          compact: true,
        );
      }
      return Rows(
        indent: 58,
        children: [
          for (final e in entries)
            RowTile(
              leading: IconMark(switch (e) {
                _ when e.amount < 0 => Symbols.restaurant_rounded,
                _ when e.label == 'Refund' => Symbols.undo_rounded,
                _ => Symbols.add_rounded,
              }, quiet: true),
              title: e.label,
              subtitle: fmt.dayTime(e.at),
              trailing: Text(
                e.amount > 0 ? '+${fmt.money(e.amount)}' : fmt.money(e.amount),
                style: context.type.number.copyWith(
                  color: e.amount > 0 ? context.colors.goodText : null,
                ),
              ),
            ),
        ],
      );
    },
  );
}

/// Adds money to a child's lunch wallet.
Future<void> showTopUp(BuildContext context, Student student) =>
    showSheet<void>(
      context,
      title: "Top up ${student.firstName}'s lunch wallet",
      builder: (_) => _TopUp(student),
    );

class _TopUp extends StatefulWidget {
  const _TopUp(this.student);

  final Student student;

  @override
  State<_TopUp> createState() => _TopUpState();
}

class _TopUpState extends State<_TopUp> {
  static const _amounts = [1000, 2000, 4000, 6000];
  int _amount = 2000;

  /// How many lunches the wallet would cover, going by what they usually cost.
  int _lunches(CanteenStore canteen) {
    final spent = [
      for (final e in canteen.historyFor(widget.student.id))
        if (e.amount < 0) -e.amount,
    ];
    if (spent.isEmpty) return 0;
    final usual = spent.fold(0, (sum, v) => sum + v) / spent.length;
    return (canteen.balance(widget.student.id) + _amount) ~/ usual;
  }

  void _add() {
    context.read<CanteenStore>().topUp(
      widget.student.id,
      _amount,
      by: context.read<SessionStore>().me.id,
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final canteen = context.watch<CanteenStore>();
    final fmt = context.fmt;
    final lunches = _lunches(canteen);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('It will have', style: context.type.small),
        BigMoney(canteen.balance(widget.student.id) + _amount, size: 46),
        Text(
          lunches == 0
              ? 'Nothing has been ordered from it yet.'
              : 'Enough for about ${Fmt.count(lunches, 'lunch', 'lunches')}.',
          style: context.type.small,
        ),
        const SizedBox(height: 18),
        Choices(
          options: [for (final a in _amounts) (a, fmt.money(a))],
          value: _amount,
          onChanged: (a) => setState(() => _amount = a),
          wrap: true,
        ),
        const SizedBox(height: 22),
        MoneySlide(
          'Slide to add ${fmt.money(_amount)}',
          icon: Symbols.add_rounded,
          onDone: _add,
        ),
        const SizedBox(height: 12),
        Text(
          'Practice payment. No card is charged.',
          textAlign: TextAlign.center,
          style: context.type.small,
        ),
      ],
    );
  }
}
