import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import 'quiz_draft.dart';

/// The numbers of a quiz's questions, to jump between them. A finished question
/// shows a tick.
class QuestionStrip extends StatelessWidget {
  const QuestionStrip({
    super.key,
    required this.questions,
    required this.open,
    required this.checked,
    required this.onOpen,
    required this.onAdd,
  });

  final List<QuestionDraft> questions;
  final int open;

  /// Whether to point out the ones that are not finished.
  final bool checked;
  final ValueChanged<int> onOpen;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final (i, q) in questions.indexed)
        Reveal(
          key: ValueKey(q.id),
          scale: .6,
          from: Offset.zero,
          child: _Step(
            i + 1,
            selected: i == open,
            ready: q.isReady,
            missing: checked && !q.isReady,
            onTap: () => onOpen(i),
          ),
        ),
      Pressable(
        onTap: onAdd,
        label: 'Add a question',
        excludeChildSemantics: true,
        radius: 24,
        dip: .9,
        child: SizedBox.square(
          dimension: 48,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: context.colors.wash,
              shape: BoxShape.circle,
            ),
            child: Icon(Symbols.add_rounded, color: context.colors.accent),
          ),
        ),
      ),
    ],
  );
}

class _Step extends StatelessWidget {
  const _Step(
    this.number, {
    required this.selected,
    required this.ready,
    required this.missing,
    required this.onTap,
  });

  final int number;
  final bool selected;
  final bool ready;
  final bool missing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final ink = selected ? p.onAccent : p.ink;
    return Pressable(
      onTap: onTap,
      selected: selected,
      label: 'Question $number, ${ready ? 'finished' : 'not finished'}',
      excludeChildSemantics: true,
      radius: 24,
      dip: .9,
      child: SizedBox.square(
        dimension: 48,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: AnimatedContainer(
                duration: context.motion(Motion.base),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? p.accent : p.canvas,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? p.accent : p.line,
                    width: 2,
                  ),
                ),
                child: Text(
                  '$number',
                  textScaler: TextScaler.noScaling,
                  style: context.type.number.copyWith(color: ink),
                ),
              ),
            ),
            if (ready || missing)
              PositionedDirectional(
                end: -3,
                bottom: -3,
                child: Container(
                  width: 21,
                  height: 21,
                  decoration: BoxDecoration(
                    color: ready ? p.goodText : p.badText,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: p.canvas,
                      width: 2,
                      strokeAlign: BorderSide.strokeAlignOutside,
                    ),
                  ),
                  child: Icon(
                    ready
                        ? Symbols.check_rounded
                        : Symbols.priority_high_rounded,
                    size: 15,
                    weight: 700,
                    color: p.canvas,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// One question being written: what to ask, the answers to choose from, which
/// one is right, and why.
class QuestionEditor extends StatelessWidget {
  const QuestionEditor(
    this.draft, {
    super.key,
    required this.number,
    required this.checked,
    required this.onChanged,
    this.onRemove,
  });

  final QuestionDraft draft;
  final int number;
  final bool checked;
  final VoidCallback onChanged;

  /// Null when this is the only question.
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final problems = draft.problems;
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppField(
            label: 'Question $number',
            hint: 'What gas do leaves take in?',
            controller: draft.prompt,
            focusNode: draft.promptFocus,
            lines: 2,
            error: checked ? problems.prompt : null,
            onChanged: (_) => onChanged(),
          ),
          const SizedBox(height: 18),
          const FieldLabel('Answers'),
          const SizedBox(height: 2),
          Text('Tap the circle beside the right one.', style: type.small),
          const SizedBox(height: 10),
          for (final (i, option) in draft.options.indexed)
            Padding(
              key: ObjectKey(option),
              padding: const EdgeInsets.only(bottom: 8),
              child: _Answer(
                option,
                index: i,
                right: draft.answer == i,
                onRight: () {
                  draft.answer = i;
                  onChanged();
                },
                onChanged: onChanged,
                onRemove: draft.options.length > QuestionDraft.fewest
                    ? () {
                        FocusScope.of(context).unfocus();
                        draft.removeOption(i);
                        onChanged();
                      }
                    : null,
              ),
            ),
          if (checked && (problems.options ?? problems.answer) != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                (problems.options ?? problems.answer)!,
                style: type.small.copyWith(color: p.badText),
              ),
            ),
          if (draft.options.length < QuestionDraft.most)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton(
                'Add an answer',
                icon: Symbols.add_rounded,
                small: true,
                kind: ButtonKind.plain,
                onPressed: () {
                  draft.addOption();
                  onChanged();
                },
              ),
            ),
          const SizedBox(height: 10),
          AppField(
            label: 'Why (optional)',
            hint: 'Shown once they have answered',
            controller: draft.why,
            lines: 2,
            onChanged: (_) => onChanged(),
          ),
          if (onRemove != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton(
                'Remove question $number',
                icon: Symbols.delete_rounded,
                small: true,
                kind: ButtonKind.plain,
                onPressed: onRemove,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Answer extends StatelessWidget {
  const _Answer(
    this.controller, {
    required this.index,
    required this.right,
    required this.onRight,
    required this.onChanged,
    required this.onRemove,
  });

  final TextEditingController controller;
  final int index;
  final bool right;
  final VoidCallback onRight;
  final VoidCallback onChanged;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final letter = String.fromCharCode(65 + index);
    return Row(
      children: [
        Pressable(
          onTap: onRight,
          selected: right,
          label: 'Answer $letter is right',
          excludeChildSemantics: true,
          radius: 22,
          dip: .86,
          child: SizedBox.square(
            dimension: 44,
            child: Center(
              child: AnimatedContainer(
                duration: context.motion(Motion.base),
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: right ? p.goodText : p.canvas,
                  border: Border.all(
                    color: right ? p.goodText : p.inkFaint,
                    width: 2,
                  ),
                ),
                child: right
                    ? DrawnTick(size: 23, color: p.canvas, width: 3.2)
                    : Text(
                        letter,
                        textScaler: TextScaler.noScaling,
                        style: context.type.number.copyWith(
                          fontSize: 14.5,
                          height: 1.1,
                          color: p.inkSoft,
                        ),
                      ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: AppField(
            controller: controller,
            hint: 'Answer $letter',
            onChanged: (_) => onChanged(),
          ),
        ),
        if (onRemove != null)
          RoundButton(
            icon: Symbols.close_rounded,
            label: 'Take out answer $letter',
            size: 44,
            iconSize: 21,
            color: p.inkSoft,
            onTap: onRemove,
          ),
      ],
    );
  }
}
