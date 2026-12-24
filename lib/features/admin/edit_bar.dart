import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// What the timetable has to say while it is being changed.
@immutable
class EditNote {
  const EditNote(this.text, {this.icon, this.tone = Tone.plain});

  /// What to do next.
  static const hint = EditNote(
    'Hold a lesson and drag it to another slot, or tap one to change it.',
    icon: Symbols.touch_app_rounded,
  );

  /// Letting go here will work.
  const EditNote.ready(this.text)
    : icon = Symbols.swap_vert_rounded,
      tone = Tone.accent;

  const EditNote.done(this.text)
    : icon = Symbols.check_circle_rounded,
      tone = Tone.good;

  const EditNote.refused(this.text)
    : icon = Symbols.block_rounded,
      tone = Tone.bad;

  final String text;
  final IconData? icon;
  final Tone tone;
}

/// Sits at the bottom while the timetable is being changed: what to do, what
/// just happened or why not, and the way out.
class EditBar extends StatelessWidget {
  const EditBar({
    super.key,
    required this.note,
    required this.onDone,
    this.action,
    this.onAction,
  });

  final EditNote note;
  final VoidCallback onDone;

  /// "Undo" after a swap, "Cancel" while choosing where a lesson goes.
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final ink = switch (note.tone) {
      Tone.good => p.goodText,
      Tone.bad => p.badText,
      Tone.accent => p.accent,
      _ => p.inkSoft,
    };
    final words = Semantics(
      liveRegion: true,
      child: Swap(
        value: note.text,
        child: Row(
          children: [
            if (note.icon != null) ...[
              Icon(note.icon, color: ink, size: 24, fill: 1),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Text(
                note.text,
                style: context.type.small.copyWith(
                  color: p.ink,
                  fontWeight: note.tone == Tone.plain
                      ? FontWeight.w400
                      : FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final buttons = [
      if (action != null)
        AppButton(
          action!,
          key: ValueKey(action),
          small: true,
          kind: ButtonKind.plain,
          onPressed: onAction,
        ),
      AppButton(
        'Done',
        key: const ValueKey('done'),
        small: true,
        onPressed: onDone,
      ),
    ];
    final tight =
        MediaQuery.textScalerOf(context).scale(10) > 12.5 ||
        MediaQuery.widthOf(context) < 360;
    // Two lines are always kept free, so the chart does not jump about as the
    // words change.
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 46),
      child: tight
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                words,
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  spacing: 6,
                  children: buttons,
                ),
              ],
            )
          : Row(
              children: [
                Expanded(child: words),
                const SizedBox(width: 10),
                ...buttons,
              ],
            ),
    );
  }
}
