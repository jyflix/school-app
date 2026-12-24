import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';

/// Opens the chat with someone, starting it when there is none. [say] is sent
/// first, so that they see it even if nothing more is written.
void chatWith(BuildContext context, String personId, {String say = ''}) {
  final me = context.read<SessionStore>().me.id;
  final chat = context.read<ChatStore>();
  final thread = chat.openWith(me, personId);
  if (say.isNotEmpty) chat.send(thread.id, me, say);
  context.open(Feature.chat, arg: thread.id);
}

/// The colour of letters, slips and sign-up sheets.
Color paperOf(Palette p) =>
    p.isDark ? const Color(0xFF26241F) : const Color(0xFFFFFAEF);

/// The cut edge of that paper.
Color paperEdge(Palette p) =>
    Color.alphaBlend(p.ink.withValues(alpha: .14), paperOf(p));

/// A date and a minute of that day as one moment.
DateTime atMinute(DateTime day, int minute) =>
    DateTime(day.year, day.month, day.day, minute ~/ 60, minute % 60);

/// Changes height with its child. With motion turned off it takes the new
/// height at once, which [AnimatedSize] cannot do: a change that takes no time
/// would finish while it is still being laid out.
class Grow extends StatelessWidget {
  const Grow({
    super.key,
    required this.child,
    this.duration = Motion.base,
    this.alignment = Alignment.topCenter,
    this.clip = Clip.hardEdge,
  });

  final Widget child;
  final Duration duration;
  final AlignmentGeometry alignment;
  final Clip clip;

  @override
  Widget build(BuildContext context) => context.calm
      ? child
      : AnimatedSize(
          duration: duration,
          curve: Motion.enter,
          alignment: alignment,
          clipBehavior: clip,
          child: child,
        );
}

/// A row with one button. The button drops below the text when text is large.
class ActionRow extends StatelessWidget {
  const ActionRow({
    super.key,
    required this.leading,
    required this.title,
    required this.detail,
    required this.action,
    required this.onAction,
    this.tone = Tone.plain,
    this.kind = ButtonKind.soft,
  });

  final Widget leading;
  final String title;
  final String detail;
  final String action;
  final VoidCallback onAction;

  /// Colours the detail, for something late.
  final Tone tone;
  final ButtonKind kind;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final button = AppButton(
      action,
      small: true,
      kind: kind,
      onPressed: onAction,
    );
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: type.row,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        Text(
          detail,
          style: type.small.copyWith(
            color: switch (tone) {
              Tone.bad => p.badText,
              Tone.warn => p.warnText,
              Tone.good => p.goodText,
              _ => p.inkSoft,
            },
          ),
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
    final stacked = context.largeText;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        crossAxisAlignment: stacked
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        children: [
          leading,
          const SizedBox(width: 14),
          Expanded(
            child: stacked
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [text, const SizedBox(height: 10), button],
                  )
                : text,
          ),
          if (!stacked) ...[const SizedBox(width: 12), button],
        ],
      ),
    );
  }
}

/// A page torn from a desk calendar.
class DateLeaf extends StatelessWidget {
  const DateLeaf(this.date, {super.key, this.quiet = false, this.size = 52});

  final DateTime date;

  /// Past dates, and dates that no longer matter.
  final bool quiet;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final fmt = context.fmt;
    final today = sameDay(date, fmt.now);
    final (band, onBand) = today
        ? (p.sun, p.onSun)
        : quiet
        ? (p.wash, p.inkSoft)
        : (p.hill, Colors.white);
    return Semantics(
      label: fmt.weekday(date),
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * .24),
        child: SizedBox(
          width: size,
          height: size * 1.14,
          child: ColoredBox(
            color: p.surface,
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  height: size * .4,
                  color: band,
                  alignment: Alignment.center,
                  child: Text(
                    fmt.dayName(date),
                    textScaler: TextScaler.noScaling,
                    style: context.type.label.copyWith(
                      color: onBand,
                      fontSize: size * .25,
                      height: 1,
                    ),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: Text(
                      '${date.day}',
                      textScaler: TextScaler.noScaling,
                      style: context.type.number.copyWith(
                        color: quiet ? p.inkSoft : p.ink,
                        fontSize: size * .44,
                        height: 1,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Slides its child in from the side when [value] changes, so that it is plain
/// the page is now about someone else. It does nothing the first time.
class SlideOnChange extends StatefulWidget {
  const SlideOnChange({super.key, required this.value, required this.child});

  final Object value;
  final Widget child;

  @override
  State<SlideOnChange> createState() => _SlideOnChangeState();
}

class _SlideOnChangeState extends State<SlideOnChange>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: Motion.slow,
    value: 1,
  );

  @override
  void didUpdateWidget(SlideOnChange old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value && !context.calm) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    child: widget.child,
    builder: (context, child) {
      final t = Motion.enter.transform(_controller.value);
      return Opacity(
        opacity: t.clamp(0, 1),
        child: Transform.translate(
          offset: Offset(28 * (1 - t), 0),
          child: child,
        ),
      );
    },
  );
}

/// What is wrong and how to fix it, next to a control that is not a text field.
/// Takes no room while [text] is null.
class ProblemLine extends StatelessWidget {
  const ProblemLine(this.text, {super.key});

  final String? text;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Grow(
      alignment: AlignmentDirectional.topStart,
      child: text == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                liveRegion: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Symbols.error_rounded,
                      size: 18,
                      fill: 1,
                      color: p.badText,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        text!,
                        style: context.type.small.copyWith(color: p.badText),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

/// Choices with their name above them, spaced like a text field and its label.
class Labelled extends StatelessWidget {
  const Labelled(this.label, {super.key, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [FieldLabel(label), const SizedBox(height: 8), child],
  );
}

/// A text field with a few common answers below it, one tap each.
class IdeaField extends StatelessWidget {
  const IdeaField({
    super.key,
    required this.controller,
    required this.ideas,
    required this.onChanged,
    this.label,
    this.hint,
    this.error,
    this.lines = 1,
    this.focusNode,
    this.many = false,
  });

  final TextEditingController controller;
  final List<String> ideas;

  /// Called after typing and after picking an idea.
  final VoidCallback onChanged;
  final String? label;
  final String? hint;
  final String? error;
  final int lines;
  final FocusNode? focusNode;

  /// Lets several ideas be picked, one after another.
  final bool many;

  bool _has(String idea) => many
      ? controller.text.toLowerCase().contains(idea.toLowerCase())
      : controller.text == idea;

  void _pick(String idea) {
    final text = controller.text.trim();
    controller.text = many && text.isNotEmpty && !_has(idea)
        ? '$text, ${idea.toLowerCase()}'
        : many && _has(idea)
        ? text
        : idea;
    onChanged();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AppField(
        controller: controller,
        focusNode: focusNode,
        label: label,
        hint: hint,
        error: error,
        lines: lines,
        onChanged: (_) => onChanged(),
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final idea in ideas)
            ListenableBuilder(
              listenable: controller,
              builder: (context, _) => ChoicePill(
                idea,
                selected: _has(idea),
                onTap: () => _pick(idea),
              ),
            ),
        ],
      ),
    ],
  );
}

/// Shown when a link leads to something that has since gone.
class GonePage extends StatelessWidget {
  const GonePage(
    this.feature, {
    super.key,
    required this.title,
    required this.message,
  });

  final Feature feature;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => PageFrame(
    title: feature.title,
    children: [EmptyState(title: title, message: message, moment: 1.25)],
  );
}
