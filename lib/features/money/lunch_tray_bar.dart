import 'package:flutter/foundation.dart' show setEquals;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'bits.dart';
import 'lunch_menu.dart' show clashLine;
import 'wallet.dart';

/// One student's lunch for a day as it stands on the tray, beside what is
/// ordered.
typedef LunchTray = ({
  String studentId,
  DateTime day,
  List<Dish> dishes,
  MealOrder? order,
});

extension TraySums on LunchTray {
  bool get isChanged =>
      !setEquals({for (final d in dishes) d.id}, {...?order?.dishIds});

  int get price => dishes.fold(0, (sum, d) => sum + d.price);

  /// What it takes out of the wallet. Less than nothing when it is cheaper than
  /// what was ordered before.
  int get cost => price - (order?.total ?? 0);
}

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
    required this.tooLate,
    required this.dishes,
    required this.others,
    required this.tray,
    required this.onDone,
  });

  final Student student;
  final DateTime day;

  /// What is already ordered for [day].
  final MealOrder? order;
  final bool canChange;

  /// Whether [day] is today, and orders for it have closed.
  final bool closed;

  /// What became of trays for today that were not ordered in time, if any. It
  /// is said whichever day and child they are looking at.
  final String? tooLate;

  /// What is on the tray now.
  final List<Dish> dishes;

  /// Trays filled for other days and not ordered yet. They go with this one.
  final List<LunchTray> others;
  final Widget tray;

  /// Called once the order for a day matches its tray, or has been cancelled.
  final ValueChanged<DateTime> onDone;

  LunchTray get _this =>
      (studentId: student.id, day: day, dishes: dishes, order: order);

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
                    context.fmt.money(_this.price),
                    style: context.type.figure.copyWith(fontSize: 26),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      if (tooLate case final line?) ...[
        Semantics(
          liveRegion: true,
          child: StatusLine(
            line,
            icon: Symbols.warning_rounded,
            tone: Tone.warn,
          ),
        ),
        const SizedBox(height: 10),
      ],
      _next(context),
    ],
  );

  /// The button, or a line that says why there is none.
  Widget _next(BuildContext context) {
    final fmt = context.fmt;
    final canteen = context.watch<CanteenStore>();
    final on = fmt.dayInline(day);
    final order = this.order;
    final past = canteen.isOver(day);
    final changed = _this.isChanged;
    final unsafe = order == null ? const <DishClash>[] : canteen.clashes(order);
    if (order != null && unsafe.isNotEmpty && !past && !changed) {
      return _Unsafe(
        student,
        unsafe,
        onCancel: canChange ? () => _cancel(context, order) : null,
      );
    }
    if (!canChange) {
      // The line above has said that orders for today have closed.
      if (closed && tooLate != null) return const SizedBox.shrink();
      return _Quiet(
        order == null
            ? closed
                  ? 'Orders for today have closed. Choose another day.'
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
    if (order != null && !changed) {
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
    // Someone who fills the whole week orders it in one go.
    final trays = [if (dishes.isNotEmpty) _this, ...others];
    final cost = trays.fold(0, (sum, t) => sum + t.cost);
    final balance = canteen.balance(student.id);
    final short = cost - balance;
    if (short > 0) {
      return _TooMuch(
        student,
        short: short,
        lunches: trays.length,
        // The money may still be enough for the one in front of them.
        only: trays.length > 1 && dishes.isNotEmpty && _this.cost <= balance
            ? AppButton(
                '${order == null ? 'Order' : 'Change'} only $on',
                kind: ButtonKind.soft,
                wide: true,
                onPressed: () => _order(context, [_this]),
              )
            : null,
      );
    }
    final fresh = trays.any((t) => t.order == null);
    final price = fmt.money(trays.fold(0, (sum, t) => sum + t.price));
    return AppButton(
      switch (trays) {
        [] => 'Order lunch',
        [final t] when t.day != day =>
          fresh
              ? 'Order lunch for ${fmt.dayInline(t.day)}, $price'
              : 'Change lunch for ${fmt.dayInline(t.day)} to $price',
        [_] => fresh ? 'Order lunch for $price' : 'Change order to $price',
        // Some may be paid for in part already, or cost less than they did.
        _ =>
          '${fresh ? 'Order' : 'Change'} ${trays.length} lunches'
              '${cost > 0 ? ' for ${fmt.money(cost)}' : ''}',
      },
      wide: true,
      onPressed: trays.isEmpty ? null : () => _order(context, trays),
    );
  }

  void _order(BuildContext context, List<LunchTray> trays) {
    final canteen = context.read<CanteenStore>();
    // What gives money back comes first, to pay for the rest.
    for (final t in [...trays]..sort((a, b) => a.cost.compareTo(b.cost))) {
      final problem = canteen.order(student.id, t.day, [
        for (final d in t.dishes) d.id,
      ]);
      if (problem != null) return Toast.problem(context, '$problem.');
      onDone(t.day);
    }
    Haptic.success(context);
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
    onDone(day);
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

/// The wallet does not cover what is on the tray, or on the trays of several
/// days together.
class _TooMuch extends StatelessWidget {
  const _TooMuch(
    this.student, {
    required this.short,
    required this.lunches,
    this.only,
  });

  final Student student;
  final int short;
  final int lunches;

  /// Orders just the lunch that is on the tray.
  final Widget? only;

  @override
  Widget build(BuildContext context) {
    final parent = context.read<SessionStore>().role == Role.parent;
    // Who to ask, for a student.
    final payer = parent
        ? null
        : context.read<DirectoryStore>().guardiansOf(student.id).firstOrNull;
    final only = this.only;
    final message = StatusLine(
      [
        'The wallet is ${context.fmt.money(short)} short'
            '${lunches > 1 ? ' for $lunches lunches' : ''}.',
        if (only == null)
          payer == null
              ? 'Top it up or take something off.'
              : 'Take something off, or ask ${payer.firstName} to top it up.'
        else if (payer != null)
          'Ask ${payer.firstName} to top it up.',
      ].join(' '),
      icon: Symbols.warning_rounded,
      tone: Tone.warn,
    );
    if (!parent && only == null) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Center(child: message),
      );
    }
    final topUp = AppButton(
      'Top up the wallet',
      wide: true,
      onPressed: () => showTopUp(context, student),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        message,
        if (only == null)
          topUp
        else if (parent)
          ButtonPair(quiet: only, main: topUp)
        else
          only,
      ],
    );
  }
}
