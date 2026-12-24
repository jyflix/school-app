import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// The foot of the merits page. Asks who, then what for, then sends it.
class MeritPanel extends StatelessWidget {
  const MeritPanel({
    super.key,
    required this.names,
    required this.reason,
    required this.buttonKey,
    required this.onReason,
    required this.onAll,
    required this.onClear,
    required this.onGive,
    required this.onSettled,
  });

  /// First names of the students chosen so far.
  final List<String> names;
  final String? reason;

  /// Where the stars set off from.
  final GlobalKey buttonKey;
  final ValueChanged<String> onReason;
  final VoidCallback onAll;
  final VoidCallback onClear;
  final VoidCallback onGive;

  /// Called once the panel has finished growing or shrinking. With motion off
  /// it changes size at once, and nothing is called.
  final VoidCallback onSettled;

  /// "Give 3 points to Maya". The line above names everyone when there are
  /// several, so the button only has to say that each of them gets the same.
  static String buttonLabel(int points, List<String> names) {
    final amount = Fmt.count(points.abs(), 'point');
    return switch ((names, points > 0)) {
      ([final one], true) => 'Give $amount to $one',
      ([final one], false) => 'Take $amount from $one',
      (_, true) => 'Give them $amount each',
      (_, false) => 'Take $amount from each',
    };
  }

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final header = Row(
      children: [
        Expanded(
          child: Text(
            names.isEmpty
                ? 'Who is it for?'
                : 'For ${names.length < 4 ? Fmt.list(names) : Fmt.count(names.length, 'student')}',
            style: type.heading,
          ),
        ),
        const SizedBox(width: 8),
        AppButton(
          names.isEmpty ? 'Choose all' : 'Clear',
          small: true,
          kind: ButtonKind.plain,
          onPressed: names.isEmpty ? onAll : onClear,
        ),
      ],
    );
    final body = names.isEmpty
        ? header
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              header,
              const SizedBox(height: 8),
              _Reasons(value: reason, onChanged: onReason),
              const SizedBox(height: 14),
              AppButton(
                reason == null
                    ? 'Choose a reason'
                    : buttonLabel(RecognitionStore.reasons[reason]!, names),
                key: buttonKey,
                wide: true,
                icon: reason == null ? null : Symbols.star_rounded,
                onPressed: reason == null ? null : onGive,
              ),
            ],
          );
    if (context.calm) return body;
    return AnimatedSize(
      duration: Motion.base,
      curve: Motion.enter,
      alignment: Alignment.topCenter,
      onEnd: onSettled,
      child: body,
    );
  }
}

/// Reasons as a sheet of star stickers, each star worth its number.
class _Reasons extends StatelessWidget {
  const _Reasons({required this.value, required this.onChanged});

  final String? value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final pills = [
      for (final MapEntry(key: reason, value: points)
          in RecognitionStore.reasons.entries)
        _ReasonPill(
          reason,
          points: points,
          selected: reason == value,
          onTap: () => onChanged(reason),
        ),
    ];
    // All of them at once when they fit, else one line to slide along.
    final roomy =
        MediaQuery.heightOf(context) > 720 &&
        MediaQuery.textScalerOf(context).scale(1) < 1.2;
    return roomy
        ? Wrap(spacing: 7, runSpacing: 7, children: pills)
        : SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(spacing: 7, children: pills),
          );
  }
}

class _ReasonPill extends StatelessWidget {
  const _ReasonPill(
    this.reason, {
    required this.points,
    required this.selected,
    required this.onTap,
  });

  final String reason;
  final int points;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final ink = selected ? p.onAccent : p.ink;
    final signed = points > 0 ? '$points' : '\u2212${-points}';
    return Pressable(
      onTap: onTap,
      selected: selected,
      dip: .94,
      radius: 99,
      label: '$reason, ${points > 0 ? '' : 'minus '}${points.abs()} points',
      excludeChildSemantics: true,
      child: AnimatedContainer(
        duration: context.motion(Motion.base),
        curve: Motion.enter,
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsetsDirectional.fromSTEB(6, 5, 12, 5),
        decoration: BoxDecoration(
          color: selected ? p.accent : p.surface,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedRotation(
              turns: selected ? .2 : 0,
              duration: context.motion(Motion.slow),
              curve: Motion.pop,
              child: SizedBox.square(
                dimension: 30,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (points > 0)
                      Icon(
                        Symbols.star_rounded,
                        fill: 1,
                        size: 31,
                        color: selected ? p.onAccent : p.accent,
                      ),
                    AnimatedRotation(
                      turns: selected ? -.2 : 0,
                      duration: context.motion(Motion.slow),
                      curve: Motion.pop,
                      child: Text(
                        signed,
                        textScaler: TextScaler.noScaling,
                        style: context.type.number.copyWith(
                          fontSize: points > 0 ? 12 : 16,
                          height: 1,
                          color: points > 0
                              ? (selected ? p.accent : p.onAccent)
                              : (selected ? p.onAccent : p.inkSoft),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 3),
            Text(
              reason,
              style: context.type.label.copyWith(color: ink, fontSize: 14.5),
            ),
          ],
        ),
      ),
    );
  }
}
