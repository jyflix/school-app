import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'bits.dart';
import 'lunch_menu.dart' show clashLine;
import 'wallet.dart';

/// The bottom of the lunch page: the tray, what it comes to, and the one thing
/// to do next with it.
class LunchTrayBar extends StatelessWidget {
  const LunchTrayBar({
    super.key,
    required this.student,
    required this.day,
    required this.order,
    required this.canChange,
    required this.closed,
    required this.dishes,
    required this.tray,
    required this.onDone,
  });

  final Student student;
  final DateTime day;

  /// What is already ordered for [day].
  final MealOrder? order;
  final bool canChange;

  /// Whether today's lunch has been served.
  final bool closed;

  /// What is on the tray now.
  final List<Dish> dishes;
  final Widget tray;

  /// Called once the order matches the tray, or has been cancelled.
  final VoidCallback onDone;

  int get _total => dishes.fold(0, (sum, d) => sum + d.price);

  bool get _changed {
    final ids = {for (final d in dishes) d.id};
    final ordered = {...?order?.dishIds};
    return ids.length != ordered.length || !ids.containsAll(ordered);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(child: tray),
          const SizedBox(width: 14),
          SizedBox(
            width: 78,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Total',
                  style: context.type.caption,
                  textAlign: TextAlign.end,
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: Odometer(
                    context.fmt.money(_total),
                    style: context.type.figure.copyWith(fontSize: 26),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      _next(context),
    ],
  );

  /// The button, or a line that says why there is none.
  Widget _next(BuildContext context) {
    final fmt = context.fmt;
    final canteen = context.watch<CanteenStore>();
    final on = fmt.dayInline(day);
    final order = this.order;
    final past = day.isBefore(dayOf(fmt.now));
    final unsafe = order == null ? const <DishClash>[] : canteen.clashes(order);
    if (order != null && unsafe.isNotEmpty && !past && !_changed) {
      return _Unsafe(
        student,
        unsafe,
        onCancel: canChange ? () => _cancel(context, order) : null,
      );
    }
    if (!canChange) {
      return _Quiet(
        order == null
            ? closed
                  ? 'Lunch has been served today. Choose another day.'
                  : 'No lunch was ordered.'
            : past
            ? 'This was lunch $on.'
            : 'Ordered for today. It can no longer be changed.',
        icon: order == null
            ? Symbols.no_meals_rounded
            : unsafe.isEmpty
            ? Symbols.check_circle_rounded
            : Symbols.history_rounded,
        tone: order == null || unsafe.isNotEmpty ? Tone.plain : Tone.good,
      );
    }
    if (order != null && !_changed) {
      final placed = _Placed('Ordered for $on');
      final cancel = AppButton(
        'Cancel lunch',
        kind: ButtonKind.danger,
        onPressed: () => _cancel(context, order),
      );
      return ButtonPair.isRoomy(context)
          ? Row(
              spacing: 10,
              children: [
                Expanded(child: placed),
                cancel,
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [placed, cancel],
            );
    }
    if (order != null && dishes.isEmpty) {
      return AppButton(
        'Cancel lunch for $on',
        wide: true,
        kind: ButtonKind.danger,
        onPressed: () => _cancel(context, order),
      );
    }
    final spare = canteen.balance(student.id) + (order?.total ?? 0);
    if (_total > spare) return _TooMuch(student, short: _total - spare);
    return AppButton(
      dishes.isEmpty
          ? 'Order lunch'
          : order == null
          ? 'Order lunch for ${fmt.money(_total)}'
          : 'Change order to ${fmt.money(_total)}',
      wide: true,
      onPressed: dishes.isEmpty ? null : () => _order(context),
    );
  }

  void _order(BuildContext context) {
    final problem = context.read<CanteenStore>().order(student.id, day, [
      for (final d in dishes) d.id,
    ]);
    if (problem != null) return Toast.problem(context, '$problem.');
    Haptic.success(context);
    onDone();
  }

  Future<void> _cancel(BuildContext context, MealOrder order) async {
    final sure = await confirm(
      context,
      title: 'Cancel lunch?',
      message:
          '${context.fmt.money(order.total)} goes back into '
          "${student.firstName}'s wallet.",
      action: 'Cancel lunch',
      cancel: 'Keep it',
      danger: true,
    );
    if (!sure || !context.mounted) return;
    if (!context.read<CanteenStore>().cancelOrder(order.id)) {
      return Toast.problem(context, 'Orders for that day have closed.');
    }
    onDone();
  }
}

/// The order is in: a tick draws itself where the button was.
class _Placed extends StatelessWidget {
  const _Placed(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final ink = context.colors.goodText;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 54),
      child: Row(
        children: [
          DrawnTick(color: ink, size: 26, width: 3.4),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              style: context.type.label.copyWith(color: ink, fontSize: 15.5),
            ),
          ),
        ],
      ),
    );
  }
}

/// What was ordered has something in it the student must not have.
class _Unsafe extends StatelessWidget {
  const _Unsafe(this.student, this.clashes, {required this.onCancel});

  final Student student;
  final List<DishClash> clashes;

  /// Null once orders have closed.
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final mine = context.read<SessionStore>().me.id == student.id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Semantics(
          liveRegion: true,
          child: StatusLine(
            '${clashLine(clashes)}, which '
            '${mine ? 'you are' : '${student.firstName} is'} allergic to.'
            '${onCancel == null ? ' Orders have closed, so speak to the front desk.' : ''}',
            icon: Symbols.warning_rounded,
            tone: Tone.bad,
          ),
        ),
        if (onCancel != null)
          AppButton(
            'Cancel lunch',
            wide: true,
            kind: ButtonKind.danger,
            onPressed: onCancel,
          ),
      ],
    );
  }
}

/// A line that says why there is nothing to do, as tall as the button it takes
/// the place of.
class _Quiet extends StatelessWidget {
  const _Quiet(this.text, {required this.icon, required this.tone});

  final String text;
  final IconData icon;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final ink = tone == Tone.good ? p.goodText : p.inkSoft;
    return Container(
      constraints: const BoxConstraints(minHeight: 54),
      alignment: Alignment.center,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: ink, size: 21, fill: 1),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              text,
              style: context.type.label.copyWith(color: ink, fontSize: 15.5),
            ),
          ),
        ],
      ),
    );
  }
}

/// The wallet does not cover what is on the tray.
class _TooMuch extends StatelessWidget {
  const _TooMuch(this.student, {required this.short});

  final Student student;
  final int short;

  @override
  Widget build(BuildContext context) {
    final parent = context.read<SessionStore>().role == Role.parent;
    final guardian = context
        .read<DirectoryStore>()
        .guardiansOf(student.id)
        .firstOrNull;
    final message = StatusLine(
      'The wallet is ${context.fmt.money(short)} short. '
      '${parent || guardian == null ? 'Top it up or take something off.' : 'Take something off, or ask ${guardian.firstName} to top it up.'}',
      icon: Symbols.warning_rounded,
      tone: Tone.warn,
    );
    if (!parent) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Center(child: message),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        message,
        AppButton(
          'Top up the wallet',
          wide: true,
          onPressed: () => showTopUp(context, student),
        ),
      ],
    );
  }
}
