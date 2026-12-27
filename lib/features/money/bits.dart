import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// How wide the screen is for its text: with letters twice as large, only half
/// as much fits beside other things.
double textRoom(BuildContext context) =>
    MediaQuery.widthOf(context) / MediaQuery.textScalerOf(context).scale(1);

/// Where a bill stands, in a few words.
({String text, IconData icon, Tone tone}) billStatus(Invoice bill, Fmt fmt) {
  final days = daysBetween(fmt.now, bill.dueOn);
  return switch (bill.stateAt(fmt.now)) {
    InvoiceState.paid => (
      text: bill.writtenOff == 0
          ? 'Paid'
          : 'Settled, ${fmt.money(bill.writtenOff)} written off',
      icon: Symbols.check_circle_rounded,
      tone: Tone.good,
    ),
    InvoiceState.overdue => (
      text: '${Fmt.count(-days, 'day')} late',
      icon: Symbols.error_rounded,
      tone: Tone.bad,
    ),
    InvoiceState.partial => (
      text: 'Part paid, due ${fmt.dayInline(bill.dueOn)}',
      icon: Symbols.timelapse_rounded,
      tone: days <= 3 ? Tone.warn : Tone.plain,
    ),
    InvoiceState.due => (
      text: 'Due ${fmt.dayInline(bill.dueOn)}',
      icon: Symbols.schedule_rounded,
      tone: days <= 3 ? Tone.warn : Tone.plain,
    ),
  };
}

/// A small icon and a few words in a status colour, for the line under a title.
class StatusLine extends StatelessWidget {
  const StatusLine(
    this.text, {
    super.key,
    required this.icon,
    this.tone = Tone.plain,
  });

  StatusLine.bill(Invoice bill, Fmt fmt, {super.key})
    : text = billStatus(bill, fmt).text,
      icon = billStatus(bill, fmt).icon,
      tone = billStatus(bill, fmt).tone;

  final String text;
  final IconData icon;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final ink = switch (tone) {
      Tone.good => p.goodText,
      Tone.warn => p.warnText,
      Tone.bad => p.badText,
      Tone.accent => p.accent,
      _ => p.inkSoft,
    };
    final line = MediaQuery.textScalerOf(context).scale(20);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Level with the first line when there are several.
        SizedBox(
          height: line,
          child: Icon(icon, size: 17, color: ink, fill: 1),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            text,
            style: context.type.small.copyWith(
              color: ink,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

/// An amount that matters, as large as the page allows. Its digits roll when it
/// changes.
class BigMoney extends StatelessWidget {
  const BigMoney(this.cents, {super.key, this.size = 58, this.color});

  final int cents;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: Odometer(
      context.fmt.money(cents),
      style: context.type.figure.copyWith(
        fontSize: size,
        letterSpacing: -size * .02,
        color: color,
      ),
    ),
  );
}

/// The name of a month, with arrows to move to the one before or after.
class MonthBar extends StatelessWidget {
  const MonthBar(
    this.month, {
    super.key,
    required this.first,
    required this.last,
    required this.onMonth,
  });

  final DateTime month;

  /// The arrows stop at these months.
  final DateTime first;
  final DateTime last;

  /// Called with the first of the month to move to. Null turns the arrows off.
  final ValueChanged<DateTime>? onMonth;

  @override
  Widget build(BuildContext context) {
    VoidCallback? step(int by) {
      final next = DateTime(month.year, month.month + by);
      if (onMonth == null || next.isBefore(first) || next.isAfter(last)) {
        return null;
      }
      return () {
        Haptic.tick(context);
        onMonth!(next);
      };
    }

    return Row(
      children: [
        Expanded(
          child: Swap(
            value: month,
            child: Text(context.fmt.month(month), style: context.type.title),
          ),
        ),
        RoundButton(
          icon: Symbols.chevron_left_rounded,
          label: 'Earlier month',
          onTap: step(-1),
        ),
        RoundButton(
          icon: Symbols.chevron_right_rounded,
          label: 'Later month',
          onTap: step(1),
        ),
      ],
    );
  }
}

/// [SlideAction], with its words shrunk to fit rather than cut off when text is
/// set very large.
class MoneySlide extends StatelessWidget {
  const MoneySlide(
    this.label, {
    super.key,
    required this.onDone,
    this.icon = Symbols.arrow_forward_rounded,
  });

  final String label;
  final VoidCallback? onDone;
  final IconData icon;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final painter = TextPainter(
        text: TextSpan(
          text: label,
          style: asShown(context, context.type.label),
        ),
        textDirection: Directionality.of(context),
        maxLines: 1,
      )..layout();
      // The thumb and the padding either side of the words.
      final fits = (box.maxWidth - 90) / painter.width;
      painter.dispose();
      return MediaQuery.withClampedTextScaling(
        maxScaleFactor: math.max(.6, fits),
        child: SlideAction(label, onDone: onDone, icon: icon),
      );
    },
  );
}

/// Two buttons side by side, or one above the other when the words need room.
class ButtonPair extends StatelessWidget {
  const ButtonPair({
    super.key,
    required this.quiet,
    required this.main,
    this.even = true,
  });

  final Widget quiet;
  final Widget main;

  /// Whether both get the same width. Otherwise [quiet] takes only what it
  /// needs.
  final bool even;

  static const gap = 10.0;

  /// Whether the two fit side by side.
  static bool isRoomy(BuildContext context) => textRoom(context) > 330;

  @override
  Widget build(BuildContext context) => isRoomy(context)
      ? Row(
          spacing: gap,
          children: [
            if (even) Expanded(child: quiet) else quiet,
            Expanded(child: main),
          ],
        )
      : Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [main, quiet],
        );
}

/// Reads a typed amount as cents: `12`, `12.5`, `1,200.00` or `12,50`. Null when
/// it is not an amount.
int? parseMoney(String text) {
  final typed = text.replaceAll(RegExp(r'\s'), '');
  // Either mark can stand before the cents. The other one then groups thousands.
  for (final (group, point) in const [(',', '.'), ('.', ',')]) {
    final match = RegExp(
      '^(\\d{1,3}(?:[$group]\\d{3})+|\\d{1,9})(?:[$point](\\d{0,2}))?\$',
    ).firstMatch(typed);
    if (match == null) continue;
    final whole = int.parse(match[1]!.replaceAll(group, ''));
    return whole * 100 + int.parse((match[2] ?? '').padRight(2, '0'));
  }
  return null;
}

/// Cents as someone would type them: `1350` or `4.20`.
String typedMoney(int cents) =>
    cents % 100 == 0 ? '${cents ~/ 100}' : (cents / 100).toStringAsFixed(2);

/// Where an amount is typed.
class MoneyField extends StatelessWidget {
  const MoneyField({
    super.key,
    required this.controller,
    this.label = 'Amount',
    this.error,
    this.help,
    this.hint,
    this.onChanged,
    this.action,
  });

  /// Without a label, for a row that already says what it is.
  const MoneyField.bare({
    super.key,
    required this.controller,
    this.hint,
    this.onChanged,
    this.action,
  }) : label = null,
       error = null,
       help = null;

  final TextEditingController controller;
  final String? label;
  final String? error;
  final String? help;
  final String? hint;
  final ValueChanged<String>? onChanged;
  final TextInputAction? action;

  @override
  Widget build(BuildContext context) => AppField(
    label: label == null ? null : '$label (${context.fmt.currency})',
    controller: controller,
    keyboard: const TextInputType.numberWithOptions(decimal: true),
    formatters: [
      FilteringTextInputFormatter.allow(RegExp('[0-9.,]')),
      LengthLimitingTextInputFormatter(10),
    ],
    hint: hint,
    error: error,
    help: help,
    onChanged: onChanged,
    action: action,
  );
}

/// How each kind of spending is shown.
extension SpendingLook on ExpenseCategory {
  IconData get icon => switch (this) {
    ExpenseCategory.supplies => Symbols.inventory_2_rounded,
    ExpenseCategory.utilities => Symbols.bolt_rounded,
    ExpenseCategory.repairs => Symbols.handyman_rounded,
    ExpenseCategory.transport => Symbols.directions_bus_rounded,
    ExpenseCategory.events => Symbols.celebration_rounded,
    ExpenseCategory.food => Symbols.restaurant_rounded,
    ExpenseCategory.other => Symbols.category_rounded,
  };
}

/// How each way of paying is shown.
extension PayMethodLook on PayMethod {
  IconData get icon => switch (this) {
    PayMethod.card => Symbols.credit_card_rounded,
    PayMethod.bank => Symbols.account_balance_rounded,
    PayMethod.cash => Symbols.payments_rounded,
    PayMethod.wallet => Symbols.wallet_rounded,
  };
}
