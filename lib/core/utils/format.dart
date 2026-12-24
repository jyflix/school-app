import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/clock.dart';
import '../../data/models/json.dart';
import '../../data/stores/directory_store.dart';

/// Turns dates, times and amounts into words. Read it with `context.fmt`.
final class Fmt {
  const Fmt({
    required this.now,
    required this.use24Hour,
    required this.currency,
  });

  final DateTime now;
  final bool use24Hour;
  final String currency;

  /// `10:24 am` or `10:24`.
  String time(DateTime t) => minute(t.hour * 60 + t.minute);

  /// A minute of the day as a time.
  String minute(int minuteOfDay) {
    final h = minuteOfDay ~/ 60 % 24;
    final m = (minuteOfDay % 60).toString().padLeft(2, '0');
    if (use24Hour) return '$h:$m';
    final hour = h % 12 == 0 ? 12 : h % 12;
    return '$hour:$m ${h < 12 ? 'am' : 'pm'}';
  }

  /// A lesson time where morning or afternoon is obvious: `10:24`, `1:10`.
  String bell(int minuteOfDay) => minute(minuteOfDay).split(' ').first;

  /// `Tuesday 17 March`.
  String weekday(DateTime t) => DateFormat('EEEE d MMMM').format(t);

  /// `17 March 2026`.
  String longDate(DateTime t) => DateFormat('d MMMM y').format(t);

  /// `17 Mar`, with the year only when it is not this one.
  String shortDate(DateTime t) =>
      DateFormat(t.year == now.year ? 'd MMM' : 'd MMM y').format(t);

  /// `Tue`.
  String dayName(DateTime t) => DateFormat('E').format(t);

  /// `March` or `March 2025`.
  String month(DateTime t) =>
      DateFormat(t.year == now.year ? 'MMMM' : 'MMMM y').format(t);

  /// `Today`, `Tomorrow`, `Yesterday`, a weekday this week, or a date.
  String day(DateTime t) {
    final days = daysBetween(now, t);
    return switch (days) {
      0 => 'Today',
      1 => 'Tomorrow',
      -1 => 'Yesterday',
      > 1 && < 7 => DateFormat('EEEE').format(t),
      _ => DateFormat(t.year == now.year ? 'E d MMM' : 'd MMM y').format(t),
    };
  }

  /// [day] in the middle of a sentence: `due tomorrow`.
  String dayInline(DateTime t) {
    final text = day(t);
    return daysBetween(now, t).abs() <= 1 ? text.toLowerCase() : text;
  }

  /// `Today, 5:00 pm`.
  String dayTime(DateTime t) => '${day(t)}, ${time(t)}';

  /// [dayTime] in the middle of a sentence: `a pass for tomorrow, 1:30 pm`.
  String dayTimeInline(DateTime t) => '${dayInline(t)}, ${time(t)}';

  /// How long ago: `Just now`, `12 min ago`, `Yesterday`.
  String ago(DateTime t) {
    final gap = now.difference(t);
    if (gap.inMinutes < 1) return 'Just now';
    if (gap.inMinutes < 60) return '${gap.inMinutes} min ago';
    if (sameDay(t, now)) return time(t);
    return day(t);
  }

  /// [ago] in the middle of a sentence: `Mr Okafor, yesterday`.
  String agoInline(DateTime t) {
    final text = ago(t);
    return text == 'Just now' || text == 'Yesterday'
        ? text.toLowerCase()
        : text;
  }

  /// `45 min`, `1 h`, `1 h 20 min`.
  static String minutes(int total) {
    if (total < 60) return '$total min';
    final h = total ~/ 60;
    final m = total % 60;
    return m == 0 ? '$h h' : '$h h $m min';
  }

  /// Cents as money: `$1,350` or `$4.20`.
  String money(num cents) {
    final whole = cents.round() % 100 == 0;
    final text = NumberFormat(whole ? '#,##0' : '#,##0.00')
        .format(cents.abs() / 100);
    return '${cents < 0 ? '\u2212' : ''}$currency$text';
  }

  /// Money for tight spaces: `$12.4k`.
  String moneyShort(num cents) {
    final units = cents.abs() / 100;
    if (units < 10000) return money((cents / 100).round() * 100);
    final text = units >= 1000000
        ? '${_trim(units / 1000000)}M'
        : '${_trim(units / 1000)}k';
    return '${cents < 0 ? '\u2212' : ''}$currency$text';
  }

  static String _trim(double v) {
    final text = v.toStringAsFixed(v < 100 ? 1 : 0);
    return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
  }

  /// A 0 to 1 share as `94%`.
  static String percent(double share) => '${(share * 100).round()}%';

  /// `18` rather than `18.0`, but `18.5` when it matters.
  static String score(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

  /// `1 book`, `3 books`.
  static String count(int n, String one, [String? many]) =>
      '${NumberFormat.decimalPattern().format(n)} ${n == 1 ? one : many ?? '${one}s'}';

  /// `Maya`, `Maya and Leo`, `Maya, Leo and Ada`.
  static String list(List<String> items) => switch (items) {
    [] => '',
    [final a] => a,
    _ => '${items.sublist(0, items.length - 1).join(', ')} and ${items.last}',
  };

  /// `Good morning`, by the time of day.
  String get greeting => switch (now.hour) {
    < 12 => 'Good morning',
    < 17 => 'Good afternoon',
    _ => 'Good evening',
  };
}

extension FmtContext on BuildContext {
  /// Formatting for the current moment, clock style and currency.
  Fmt get fmt => Fmt(
    now: read<SchoolClock>().now,
    use24Hour: MediaQuery.alwaysUse24HourFormatOf(this),
    currency: read<DirectoryStore>().info.currency,
  );
}
