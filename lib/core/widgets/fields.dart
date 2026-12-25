import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../motion/motion.dart';
import '../motion/pressable.dart';
import '../theme/theme.dart';
import '../utils/format.dart';
import 'fit_text.dart';
import 'pickers.dart';
import 'roomy.dart';

/// A text field with its label above it.
class AppField extends StatelessWidget {
  const AppField({
    super.key,
    this.label,
    this.controller,
    this.hint,
    this.error,
    this.help,
    this.lines = 1,
    this.keyboard,
    this.action,
    this.onChanged,
    this.onSubmitted,
    this.obscure = false,
    this.autofocus = false,
    this.icon,
    this.trailing,
    this.formatters,
    this.capitalization = TextCapitalization.sentences,
    this.autofillHints,
    this.focusNode,
    this.maxLength,
  });

  final String? label;
  final TextEditingController? controller;
  final String? hint;

  /// What is wrong and how to fix it. Shown in place of [help].
  final String? error;
  final String? help;

  /// More than one makes it a text area that grows.
  final int lines;
  final TextInputType? keyboard;
  final TextInputAction? action;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool obscure;
  final bool autofocus;
  final IconData? icon;
  final Widget? trailing;
  final List<TextInputFormatter>? formatters;
  final TextCapitalization capitalization;
  final Iterable<String>? autofillHints;
  final FocusNode? focusNode;
  final int? maxLength;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: ExcludeSemantics(child: FieldLabel(label!)),
          ),
        Semantics(
          label: label,
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            minLines: lines > 1 ? lines : null,
            maxLines: lines > 1 ? lines + 6 : 1,
            maxLength: maxLength,
            keyboardType:
                keyboard ?? (lines > 1 ? TextInputType.multiline : null),
            textInputAction:
                action ??
                (lines > 1 ? TextInputAction.newline : TextInputAction.next),
            onChanged: onChanged,
            onSubmitted: onSubmitted,
            obscureText: obscure,
            autofocus: autofocus,
            autofillHints: autofillHints,
            textCapitalization: capitalization,
            inputFormatters: formatters,
            style: context.type.body.copyWith(height: lines > 1 ? 1.5 : 1.3),
            decoration: InputDecoration(
              hintText: hint,
              errorText: error,
              helperText: help,
              helperMaxLines: 3,
              helperStyle: context.type.small,
              counterText: '',
              prefixIcon: icon == null
                  ? null
                  : Icon(icon, color: p.inkFaint, size: 22),
              suffixIcon: trailing,
            ),
          ),
        ),
      ],
    );
  }
}

/// The label above a form control.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: context.type.label.copyWith(fontSize: 15));
}

/// A rounded search box with a clear button.
class SearchField extends StatefulWidget {
  const SearchField({
    super.key,
    required this.hint,
    required this.onChanged,
    this.controller,
    this.autofocus = false,
  });

  final String hint;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;
  final bool autofocus;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  TextEditingController? _own;
  TextEditingController get _text =>
      widget.controller ?? (_own ??= TextEditingController());

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    OutlineInputBorder border(Color c, double w) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(99),
      borderSide: BorderSide(color: c, width: w),
    );
    return Semantics(
      label: widget.hint,
      child: TextField(
        controller: _text,
        autofocus: widget.autofocus,
        onChanged: widget.onChanged,
        textInputAction: TextInputAction.search,
        style: context.type.body.copyWith(height: 1.3),
        decoration: InputDecoration(
          hint: FitText(
            widget.hint,
            style: context.type.body.copyWith(height: 1.3, color: p.inkFaint),
            smallest: .5,
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: 13),
          enabledBorder: border(Colors.transparent, 1),
          focusedBorder: border(p.accent, 2),
          prefixIcon: Padding(
            padding: const EdgeInsetsDirectional.only(start: 16, end: 10),
            child: Icon(Symbols.search_rounded, color: p.inkFaint, size: 22),
          ),
          prefixIconConstraints: const BoxConstraints(minHeight: 48),
          suffixIcon: ValueListenableBuilder(
            valueListenable: _text,
            builder: (context, value, _) => AnimatedScale(
              scale: value.text.isEmpty ? 0 : 1,
              duration: context.motion(Motion.base),
              curve: Motion.pop,
              child: IconButton(
                icon: Icon(Symbols.cancel_rounded, fill: 1, color: p.inkFaint),
                tooltip: 'Clear',
                onPressed: () {
                  _text.clear();
                  widget.onChanged('');
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pick one of a few, shown as pills. Scrolls sideways unless [wrap] is set.
class Choices<T> extends StatelessWidget {
  const Choices({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.icons = const {},
    this.wrap = false,
    this.edge = 0,
  });

  final List<(T, String)> options;
  final T? value;
  final ValueChanged<T> onChanged;
  final Map<T, IconData> icons;
  final bool wrap;

  /// Extra scroll padding at both ends, to let pills run to the screen edge.
  final double edge;

  @override
  Widget build(BuildContext context) => _pills(
    wrap: wrap,
    edge: edge,
    children: [
      for (final (v, text) in options)
        ChoicePill(
          text,
          icon: icons[v],
          selected: v == value,
          onTap: () => onChanged(v),
        ),
    ],
  );
}

/// Pick any number of a few.
class MultiChoices<T> extends StatelessWidget {
  const MultiChoices({
    super.key,
    required this.options,
    required this.values,
    required this.onChanged,
    this.wrap = true,
  });

  final List<(T, String)> options;
  final Set<T> values;
  final ValueChanged<Set<T>> onChanged;
  final bool wrap;

  @override
  Widget build(BuildContext context) => _pills(
    wrap: wrap,
    children: [
      for (final (v, text) in options)
        ChoicePill(
          text,
          icon: values.contains(v) ? Symbols.check_rounded : null,
          selected: values.contains(v),
          onTap: () {
            final next = {...values};
            if (!next.remove(v)) next.add(v);
            onChanged(next);
          },
        ),
    ],
  );
}

Widget _pills({
  required bool wrap,
  required List<Widget> children,
  double edge = 0,
}) => wrap
    ? Wrap(spacing: 8, runSpacing: 8, children: children)
    : SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: EdgeInsets.symmetric(horizontal: edge),
        child: Row(
          children: [
            for (final (i, c) in children.indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              c,
            ],
          ],
        ),
      );

class ChoicePill extends StatelessWidget {
  const ChoicePill(
    this.label, {
    super.key,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final ink = selected ? p.onAccent : p.ink;
    return Pressable(
      onTap: onTap,
      selected: selected,
      dip: .94,
      radius: 99,
      child: AnimatedContainer(
        duration: context.motion(Motion.base),
        curve: Motion.enter,
        constraints: const BoxConstraints(minHeight: 44),
        padding: EdgeInsetsDirectional.fromSTEB(
          icon == null ? 16 : 12,
          9,
          16,
          9,
        ),
        decoration: BoxDecoration(
          color: selected ? p.accent : p.surface,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 19, color: ink, fill: selected ? 1 : 0),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.type.label.copyWith(color: ink, fontSize: 15),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Two to four views of the same thing, with a thumb that slides between them.
class Segments<T> extends StatelessWidget {
  const Segments({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final index = options.indexWhere((o) => o.$1 == value);
    final n = options.length;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(Corners.tile),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedAlign(
              duration: context.motion(Motion.slow),
              curve: Motion.enter,
              alignment: AlignmentDirectional(
                n < 2 ? 0 : -1 + 2 * index / (n - 1),
                0,
              ),
              child: FractionallySizedBox(
                widthFactor: 1 / n,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: p.accent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final (v, text) in options)
                Expanded(
                  child: Pressable(
                    onTap: () => onChanged(v),
                    selected: v == value,
                    dip: .96,
                    radius: 12,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 44),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 8,
                      ),
                      child: AnimatedDefaultTextStyle(
                        duration: context.motion(Motion.base),
                        style: context.type.label.copyWith(
                          fontSize: 15,
                          color: v == value ? p.onAccent : p.inkSoft,
                        ),
                        child: FitText(
                          text,
                          smallest: .65,
                          beside: [for (final (_, other) in options) other],
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Looks like a text field, opens something when tapped.
class PickerField extends StatelessWidget {
  const PickerField({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.icon = Symbols.expand_more_rounded,
    this.hint = 'Choose',
    this.error,
  });

  final String label;

  /// Null shows [hint].
  final String? value;
  final VoidCallback onTap;
  final IconData icon;
  final String hint;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 7),
          child: ExcludeSemantics(child: FieldLabel(label)),
        ),
        Pressable(
          onTap: onTap,
          label: '$label, ${value ?? hint}',
          excludeChildSemantics: true,
          dip: .985,
          radius: Corners.control,
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(Corners.control),
              border: Border.all(color: error == null ? p.line : p.badText),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    value ?? hint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.body.copyWith(
                      color: value == null ? p.inkFaint : p.ink,
                      height: 1.3,
                    ),
                  ),
                ),
                Icon(icon, color: p.inkFaint, size: 22),
              ],
            ),
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 7, 16, 0),
            child: Text(
              error!,
              style: context.type.small.copyWith(color: p.badText),
            ),
          ),
      ],
    );
  }
}

/// Picks a date.
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.first,
    this.last,
    this.schoolDaysOnly = false,
    this.error,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final DateTime? first;
  final DateTime? last;
  final bool schoolDaysOnly;
  final String? error;

  @override
  Widget build(BuildContext context) => PickerField(
    label: label,
    value: value == null ? null : context.fmt.day(value!),
    hint: 'Pick a day',
    icon: Symbols.calendar_month_rounded,
    error: error,
    onTap: () async {
      final now = context.fmt.now;
      bool allowed(DateTime d) =>
          !schoolDaysOnly || d.weekday <= DateTime.friday;
      final from = first ?? DateTime(now.year - 1);
      var initial = value ?? now;
      if (initial.isBefore(from)) initial = from;
      while (!allowed(initial)) {
        initial = DateTime(initial.year, initial.month, initial.day + 1);
      }
      final picked = await pickDay(
        context,
        title: label,
        value: initial,
        first: from,
        last: last ?? DateTime(now.year + 2),
        schoolDaysOnly: schoolDaysOnly,
      );
      if (picked != null) onChanged(picked);
    },
  );
}

/// Picks a time, given and returned in minutes after midnight.
class TimeField extends StatelessWidget {
  const TimeField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final int? value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => PickerField(
    label: label,
    value: value == null ? null : context.fmt.minute(value!),
    hint: 'Pick a time',
    icon: Symbols.schedule_rounded,
    onTap: () async {
      final picked = await pickTime(
        context,
        title: label,
        value: value ?? 12 * 60,
      );
      if (picked != null) onChanged(picked);
    },
  );
}

/// Minus, a number, plus.
class CountField extends StatelessWidget {
  const CountField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 100,
    this.step = 1,
    this.format,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;
  final int step;
  final String Function(int)? format;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final text = format?.call(value) ?? '$value';
    Widget button(IconData icon, int next, String name) {
      final allowed = next >= min && next <= max;
      return Pressable(
        onTap: allowed ? () => onChanged(next) : null,
        label: '$name, $label $text',
        dip: .86,
        radius: 22,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: p.wash, shape: BoxShape.circle),
          child: Icon(
            icon,
            size: 22,
            color: allowed ? (p.isDark ? p.ink : p.accent) : p.inkFaint,
          ),
        ),
      );
    }

    final counter = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        button(Symbols.remove_rounded, value - step, 'Less'),
        Container(
          constraints: const BoxConstraints(minWidth: 76),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Center(child: Text(text, style: context.type.number)),
        ),
        button(Symbols.add_rounded, value + step, 'More'),
      ],
    );
    return context.cramped
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 7,
            children: [FieldLabel(label), counter],
          )
        : Row(
            children: [
              Expanded(child: FieldLabel(label)),
              counter,
            ],
          );
  }
}

/// A setting that is on or off.
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.leading,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Widget? leading;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 14)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.type.row),
                  if (subtitle != null)
                    Text(subtitle!, style: context.type.small),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Switch(
              value: value,
              onChanged: (v) {
                Haptic.tap(context);
                onChanged(v);
              },
            ),
          ],
        ),
      ),
    ),
  );
}
