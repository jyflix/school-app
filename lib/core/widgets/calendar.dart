import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/json.dart';
import '../motion/motion.dart';
import '../motion/pressable.dart';
import '../motion/resize.dart';
import '../motion/reveal.dart';
import '../theme/theme.dart';
import '../utils/format.dart';
import 'buttons.dart';

/// A month of days, starting on Monday. Swipe or use the arrows to move.
class MonthGrid extends StatefulWidget {
  const MonthGrid({
    super.key,
    required this.month,
    required this.onMonth,
    required this.day,
    this.first,
    this.last,
  });

  /// Any date in the month to show.
  final DateTime month;

  /// Called with the first of the month to move to.
  final ValueChanged<DateTime> onMonth;

  /// Builds a day. Most screens return a [MonthDay].
  final Widget Function(BuildContext context, DateTime date) day;

  /// The arrows stop at these months.
  final DateTime? first;
  final DateTime? last;

  @override
  State<MonthGrid> createState() => _MonthGridState();
}

class _MonthGridState extends State<MonthGrid> {
  bool _forward = true;

  DateTime get _month => DateTime(widget.month.year, widget.month.month);

  @override
  void didUpdateWidget(MonthGrid old) {
    super.didUpdateWidget(old);
    if (old.month != widget.month) {
      _forward = widget.month.isAfter(old.month);
    }
  }

  DateTime? _step(int by) {
    final next = DateTime(_month.year, _month.month + by);
    final first = widget.first, last = widget.last;
    if (first != null && next.isBefore(DateTime(first.year, first.month))) {
      return null;
    }
    if (last != null && next.isAfter(last)) return null;
    return next;
  }

  void _go(int by) {
    final next = _step(by);
    if (next == null) return;
    Haptic.tick(context);
    widget.onMonth(next);
  }

  @override
  Widget build(BuildContext context) {
    final month = _month;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v.abs() > 180) _go(v < 0 ? 1 : -1);
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Swap(
                  value: month,
                  up: _forward,
                  child: Text(
                    context.fmt.month(month),
                    style: context.type.heading,
                  ),
                ),
              ),
              RoundButton(
                icon: Symbols.chevron_left_rounded,
                label: 'Previous month',
                onTap: _step(-1) == null ? null : () => _go(-1),
              ),
              RoundButton(
                icon: Symbols.chevron_right_rounded,
                label: 'Next month',
                onTap: _step(1) == null ? null : () => _go(1),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ExcludeSemantics(
            child: Row(
              children: [
                for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                  Expanded(
                    child: Text(
                      d,
                      textAlign: TextAlign.center,
                      style: context.type.caption,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Resize(
            child: ClipRect(
              child: AnimatedSwitcher(
                duration: context.motion(Motion.slow),
                reverseDuration: context.motion(Motion.quick),
                switchInCurve: Motion.enter,
                switchOutCurve: Motion.exit,
                layoutBuilder: (current, previous) => Stack(
                  children: [
                    for (final p in previous)
                      Positioned(left: 0, right: 0, top: 0, child: p),
                    ?current,
                  ],
                ),
                transitionBuilder: (child, animation) {
                  final entering = child.key == ValueKey(month);
                  final side = entering == _forward ? 1.0 : -1.0;
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: animation.drive(
                        Tween(begin: Offset(side * .3, 0), end: Offset.zero),
                      ),
                      child: child,
                    ),
                  );
                },
                child: KeyedSubtree(
                  key: ValueKey(month),
                  child: _weeks(context, month),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _weeks(BuildContext context, DateTime month) {
    final lead = month.weekday - 1;
    final length = DateTime(month.year, month.month + 1, 0).day;
    final rows = ((lead + length) / 7).ceil();
    return Column(
      children: [
        for (var r = 0; r < rows; r++)
          Row(
            children: [
              for (var c = 0; c < 7; c++)
                Expanded(
                  child: switch (r * 7 + c - lead + 1) {
                    final n when n < 1 || n > length => const SizedBox(),
                    final n => widget.day(
                      context,
                      DateTime(month.year, month.month, n),
                    ),
                  },
                ),
            ],
          ),
      ],
    );
  }
}

/// One day in a [MonthGrid].
class MonthDay extends StatelessWidget {
  const MonthDay(
    this.date, {
    super.key,
    this.fill,
    this.ink,
    this.today = false,
    this.selected = false,
    this.quiet = false,
    this.dots = const [],
    this.label,
    this.onTap,
  });

  final DateTime date;

  /// Colours the whole day, for a status.
  final Color? fill;
  final Color? ink;

  /// Marks today with the sun.
  final bool today;
  final bool selected;

  /// Weekends, holidays and days with nothing in them.
  final bool quiet;

  /// Up to three small dots below the number.
  final List<Color> dots;

  /// What the day means, read after the date.
  final String? label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final (background, foreground) = selected
        ? (p.accent, p.onAccent)
        : (fill, ink ?? (quiet ? p.inkFaint : p.ink));
    return Pressable(
      onTap: onTap,
      selected: onTap == null ? null : selected,
      excludeChildSemantics: true,
      label: [
        DateFormat('EEEE d MMMM').format(date),
        if (today) 'today',
        ?label,
      ].join(', '),
      dip: .88,
      radius: 14,
      child: Container(
        height: 46,
        alignment: Alignment.center,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            AnimatedContainer(
              duration: context.motion(Motion.base),
              curve: Motion.enter,
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: background,
                shape: BoxShape.circle,
                border: today && !selected
                    ? Border.all(color: p.sun, width: 2.5)
                    : null,
              ),
              child: Text(
                '${date.day}',
                textScaler: MediaQuery.textScalerOf(context)
                    .clamp(maxScaleFactor: 1.3),
                style: context.type.number.copyWith(
                  fontSize: 16,
                  color: foreground,
                  fontWeight: today || selected
                      ? FontWeight.w700
                      : FontWeight.w500,
                ),
              ),
            ),
            if (dots.isNotEmpty)
              Positioned(
                bottom: selected ? 6 : 3,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final c in dots.take(3))
                      Container(
                        width: 5,
                        height: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        decoration: BoxDecoration(
                          color: selected ? p.onAccent : c,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A row of days to choose from, such as a school week. The highlight slides to
/// the chosen one, and today wears the sun.
class DayStrip extends StatelessWidget {
  const DayStrip({
    super.key,
    required this.days,
    required this.value,
    required this.onChanged,
    this.marked,
    this.begun,
  });

  /// Seven at most.
  final List<DateTime> days;
  final DateTime value;
  final ValueChanged<DateTime> onChanged;

  /// Puts a tick under days that are done, such as lunch already ordered.
  final bool Function(DateTime day)? marked;

  /// Puts an open ring under days with something still to finish, such as lunch
  /// that is chosen but not ordered.
  final bool Function(DateTime day)? begun;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final fmt = context.fmt;
    final index = days.indexWhere((d) => sameDay(d, value));
    final n = days.length;
    return Stack(
      children: [
        if (index >= 0)
          Positioned.fill(
            child: AnimatedAlign(
              duration: context.motion(Motion.slow),
              curve: Motion.enter,
              alignment: Alignment(n < 2 ? 0 : -1 + 2 * index / (n - 1), 0),
              child: FractionallySizedBox(
                widthFactor: 1 / n,
                heightFactor: 1,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: p.accent,
                      borderRadius: BorderRadius.circular(Corners.tile),
                    ),
                  ),
                ),
              ),
            ),
          ),
        Row(
          children: [
            for (final (i, d) in days.indexed)
              Expanded(
                child: _StripDay(
                  day: d,
                  name: fmt.dayName(d),
                  selected: i == index,
                  today: sameDay(d, fmt.now),
                  marked: marked?.call(d) ?? false,
                  begun: begun?.call(d) ?? false,
                  onTap: () => onChanged(d),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _StripDay extends StatelessWidget {
  const _StripDay({
    required this.day,
    required this.name,
    required this.selected,
    required this.today,
    required this.marked,
    required this.begun,
    required this.onTap,
  });

  final DateTime day;
  final String name;
  final bool selected;
  final bool today;
  final bool marked;
  final bool begun;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final duration = context.motion(Motion.base);
    return Pressable(
      onTap: onTap,
      selected: selected,
      excludeChildSemantics: true,
      label: [
        DateFormat('EEEE d MMMM').format(day),
        if (today) 'today',
        if (begun) 'not finished' else if (marked) 'done',
      ].join(', '),
      dip: .92,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Column(
          children: [
            AnimatedDefaultTextStyle(
              duration: duration,
              style: context.type.caption.copyWith(
                color: selected ? p.onAccent : p.inkSoft,
              ),
              child: Text(name, maxLines: 1),
            ),
            const SizedBox(height: 1),
            AnimatedDefaultTextStyle(
              duration: duration,
              style: context.type.number.copyWith(
                fontSize: 20,
                color: selected ? p.onAccent : p.ink,
              ),
              child: Text('${day.day}', maxLines: 1),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 14,
              child: begun
                  ? Icon(
                      Symbols.circle_rounded,
                      size: 12,
                      weight: 700,
                      color: selected ? p.onAccent : p.accent,
                    )
                  : marked
                  ? Icon(
                      Symbols.check_rounded,
                      size: 14,
                      weight: 700,
                      color: selected ? p.onAccent : p.goodText,
                    )
                  : today
                  ? Container(
                      width: 8,
                      height: 8,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        // The pale tile of a chosen day in the dark would
                        // swallow the sun.
                        color: selected && p.isDark ? p.onAccent : p.sun,
                        shape: BoxShape.circle,
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// Large number keys, for codes and marks.
class Keypad extends StatelessWidget {
  const Keypad({
    super.key,
    required this.onKey,
    required this.onBack,
    this.extra,
    this.onExtra,
    this.keyHeight = 58,
  });

  final ValueChanged<String> onKey;
  final VoidCallback onBack;

  /// The bottom-left key, such as `.5` or `Absent`. Blank by default.
  final String? extra;
  final VoidCallback? onExtra;
  final double keyHeight;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    Widget key(Widget child, VoidCallback? onTap, String label) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Pressable(
          onTap: onTap,
          label: label,
          excludeChildSemantics: true,
          dip: .92,
          child: Container(
            height: keyHeight,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(Corners.tile),
            ),
            child: child,
          ),
        ),
      ),
    );
    Widget digit(String d) => key(
      Text(
        d,
        textScaler: TextScaler.noScaling,
        style: context.type.number.copyWith(fontSize: 26),
      ),
      () => onKey(d),
      d,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final row in const ['123', '456', '789'])
          Row(children: [for (final d in row.split('')) digit(d)]),
        Row(
          children: [
            if (extra == null)
              const Spacer()
            else
              key(
                Text(
                  extra!,
                  textScaler: TextScaler.noScaling,
                  style: context.type.label,
                ),
                onExtra,
                extra!,
              ),
            digit('0'),
            key(
              Icon(Symbols.backspace_rounded, color: p.ink, size: 24),
              onBack,
              'Delete',
            ),
          ],
        ),
      ],
    );
  }
}
