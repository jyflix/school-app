import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// A first and a last day. The first is never after the last.
typedef DayRange = ({DateTime from, DateTime to});

/// The days a request is for or, when someone was back early, those they were
/// really away.
DayRange daysOff(LeaveRequest r) =>
    (from: r.from, to: r.until.isBefore(r.from) ? r.from : r.until);

/// School days in a range, counting both ends.
int schoolDaysIn(DayRange r) {
  var n = 0;
  for (var d = r.from; !d.isAfter(r.to); d = addDays(d, 1)) {
    if (isSchoolDay(d)) n++;
  }
  return n;
}

/// `Friday 20 March`, `Friday 20 to Monday 23 March`.
String rangeInWords(BuildContext context, DayRange r) {
  final fmt = context.fmt;
  if (sameDay(r.from, r.to)) return fmt.weekday(r.from);
  final from = fmt.weekday(r.from);
  final to = fmt.weekday(r.to);
  // The month is said once when both days share it.
  final month = ' ${fmt.month(r.from).split(' ').first}';
  final start = r.from.month == r.to.month && from.endsWith(month)
      ? from.substring(0, from.length - month.length)
      : from;
  return '$start to $to';
}

/// `Friday 20 March`, `20 to 23 March`, `30 March to 2 April`: for beside the
/// calendar leaves, which name the days already.
String rangeShort(BuildContext context, DayRange r) {
  final fmt = context.fmt;
  if (sameDay(r.from, r.to)) return fmt.weekday(r.from);
  final to = '${r.to.day} ${fmt.month(r.to)}';
  final sameMonth = r.from.month == r.to.month && r.from.year == r.to.year;
  return sameMonth
      ? '${r.from.day} to $to'
      : '${r.from.day} ${fmt.month(r.from)} to $to';
}

/// Picks a stretch of days on a month: tap the first, then the last. Whichever
/// is earlier becomes the first, so they can never be the wrong way round.
class DayRangePicker extends StatefulWidget {
  const DayRangePicker({
    super.key,
    required this.value,
    required this.onChanged,
    required this.first,
    required this.last,
    this.taken,
  });

  final DayRange value;
  final ValueChanged<DayRange> onChanged;

  /// Days outside these cannot be picked.
  final DateTime first;
  final DateTime last;

  /// Days that already have a request.
  final bool Function(DateTime day)? taken;

  @override
  State<DayRangePicker> createState() => _DayRangePickerState();
}

class _DayRangePickerState extends State<DayRangePicker> {
  late DateTime _month = widget.value.from;

  /// The day tapped first, while the last one is still to come.
  DateTime? _anchor;

  @override
  void didUpdateWidget(DayRangePicker old) {
    super.didUpdateWidget(old);
    final moved = old.value.from != widget.value.from;
    if (moved && _anchor == null) _month = widget.value.from;
  }

  void _tap(DateTime day) {
    final anchor = _anchor;
    if (anchor == null || sameDay(anchor, day)) {
      setState(() => _anchor = anchor == null ? day : null);
      widget.onChanged((from: day, to: day));
      return;
    }
    setState(() => _anchor = null);
    widget.onChanged(
      day.isBefore(anchor) ? (from: day, to: anchor) : (from: anchor, to: day),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final today = dayOf(context.fmt.now);
    final range = widget.value;
    return MonthGrid(
      month: _month,
      onMonth: (m) => setState(() => _month = m),
      first: widget.first,
      last: widget.last,
      day: (context, d) {
        final open =
            isSchoolDay(d) &&
            !d.isBefore(widget.first) &&
            !d.isAfter(widget.last);
        final inside = !d.isBefore(range.from) && !d.isAfter(range.to);
        final isFrom = sameDay(d, range.from);
        final isTo = sameDay(d, range.to);
        final taken = widget.taken?.call(d) ?? false;
        return Stack(
          alignment: Alignment.center,
          children: [
            // The band runs from the middle of the first day to the middle of
            // the last, passing under any weekend between them.
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Expanded(child: _band(p, inside && !isFrom)),
                    Expanded(child: _band(p, inside && !isTo)),
                  ],
                ),
              ),
            ),
            MonthDay(
              d,
              today: sameDay(d, today),
              selected: isFrom || isTo,
              quiet: !open,
              dots: [if (taken) p.inkFaint],
              label: taken
                  ? 'already asked for'
                  : inside
                  ? 'chosen'
                  : null,
              onTap: open ? () => _tap(d) : null,
            ),
          ],
        );
      },
    );
  }

  Widget _band(Palette p, bool on) => AnimatedContainer(
    duration: context.motion(Motion.base),
    curve: Motion.enter,
    height: 40,
    color: on ? p.wash : p.wash.withValues(alpha: 0),
  );
}
