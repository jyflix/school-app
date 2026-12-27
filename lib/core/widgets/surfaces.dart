import 'dart:math' as math;

import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/stores/directory_store.dart';
import '../motion/folding.dart';
import '../motion/motion.dart';
import '../motion/pressable.dart';
import '../theme/theme.dart';
import 'buttons.dart';
import 'fit_text.dart';
import 'roomy.dart';

/// A tinted area that groups related content. Use it when a group needs to
/// stand apart; most lists sit straight on the page.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(18),
    this.color,
    this.radius = Corners.panel,
    this.outlined = false,
    this.label,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final double radius;

  /// A hairline in place of a fill.
  final bool outlined;

  /// What screen readers say when the panel is a button.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final body = AnimatedContainer(
      duration: context.motion(Motion.base),
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: color ?? (outlined ? Colors.transparent : p.surface),
        borderRadius: BorderRadius.circular(radius),
        border: outlined ? Border.all(color: p.line) : null,
      ),
      padding: padding,
      child: child,
    );
    if (onTap == null) return body;
    return Pressable(onTap: onTap, radius: radius, label: label, child: body);
  }
}

/// A titled stretch of a page.
class Section extends StatelessWidget {
  const Section({
    super.key,
    required this.title,
    required this.child,
    this.action,
    this.onAction,
    this.top = 30,
  });

  final String title;
  final Widget child;

  /// A short link beside the title, e.g. "See all".
  final String? action;
  final VoidCallback? onAction;
  final double top;

  @override
  Widget build(BuildContext context) {
    final cramped = context.cramped;
    final heading = Semantics(
      headingLevel: 2,
      child: Text(title, style: context.type.title),
    );
    final link = action == null
        ? null
        : Pressable(
            onTap: onAction,
            child: Container(
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              padding: EdgeInsetsDirectional.only(start: cramped ? 0 : 12),
              child: Align(
                alignment: cramped
                    ? AlignmentDirectional.centerStart
                    : AlignmentDirectional.centerEnd,
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  action!,
                  style: context.type.label.copyWith(
                    color: context.colors.accent,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
          );
    // A link is taller than the title, so it borrows from the space around.
    final spare = link == null ? 0.0 : 4.0;
    return Padding(
      padding: EdgeInsets.only(top: math.max(0, top - spare)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            // Very large words push the link below a title it no longer fits by.
            child: cramped
                ? Wrap(
                    spacing: 12,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [heading, ?link],
                  )
                : Row(
                    children: [
                      Expanded(child: heading),
                      ?link,
                    ],
                  ),
          ),
          SizedBox(height: 8 - spare),
          child,
        ],
      ),
    );
  }
}

/// One line in a list: something on the left, a name, a detail, and something on
/// the right. Rows that open something get a chevron unless [trailing] is set.
class RowTile extends StatelessWidget {
  const RowTile({
    super.key,
    required this.title,
    this.leading,
    this.subtitle,
    this.subtitleWidget,
    this.trailing,
    this.onTap,
    this.onLongPress,
    this.padding = const EdgeInsets.symmetric(vertical: 11),
    this.titleStyle,
    this.maxSubtitleLines = 2,
    this.label,
  });

  final String title;
  final Widget? leading;
  final String? subtitle;

  /// Replaces [subtitle] when plain text is not enough.
  final Widget? subtitleWidget;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsetsGeometry padding;
  final TextStyle? titleStyle;
  final int maxSubtitleLines;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final p = context.colors;
    // What stands at the end moves under the words when both need the room.
    final below = switch (trailing) {
      Roomy() => context.largeText,
      Text() || Flex() => context.cramped,
      _ => false,
    };
    final row = Padding(
      padding: padding,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 14)],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WholeWords(
                    title,
                    style: titleStyle ?? type.row,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (subtitleWidget != null || subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child:
                          subtitleWidget ??
                          WholeWords(
                            subtitle!,
                            style: type.small,
                            maxLines: maxSubtitleLines,
                            overflow: TextOverflow.ellipsis,
                          ),
                    ),
                  if (below)
                    Padding(
                      padding: const EdgeInsets.only(top: 7),
                      child: trailing,
                    ),
                ],
              ),
            ),
            if (trailing != null && !below) ...[
              const SizedBox(width: 12),
              trailing!,
            ],
            if (trailing == null && onTap != null) ...[
              const SizedBox(width: 8),
              Icon(Symbols.chevron_right_rounded, color: p.inkFaint, size: 22),
            ],
          ],
        ),
      ),
    );
    if (onTap == null) return MergeSemantics(child: row);
    return Pressable(
      onTap: onTap,
      onLongPress: onLongPress,
      label: label,
      dip: .985,
      child: row,
    );
  }
}

/// Rows with hairlines between them.
class Rows extends StatelessWidget {
  const Rows({super.key, required this.children, this.indent = 0})
    : folding = false;

  /// Rows that come and go while the page is open. They fold open and shut, so
  /// that nothing below them jumps. Each needs a key of its own.
  const Rows.folding({super.key, required this.children, this.indent = 0})
    : folding = true;

  final List<Widget> children;

  /// How far each hairline starts from the left, to line up with row titles.
  final double indent;
  final bool folding;

  @override
  Widget build(BuildContext context) {
    final line = Divider(indent: indent, color: context.colors.line, height: 1);
    if (folding) {
      return FoldingColumn(
        children: [
          for (final (i, child) in children.indexed)
            Column(
              key: child.key,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [if (i > 0) line, child],
            ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, child) in children.indexed) ...[if (i > 0) line, child],
      ],
    );
  }
}

enum Tone { plain, accent, live, good, warn, bad }

/// A short status word in a pill.
class Tag extends StatelessWidget implements Roomy {
  const Tag(this.label, {super.key, this.icon, this.tone = Tone.plain});

  final String label;
  final IconData? icon;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final (fill, ink) = switch (tone) {
      Tone.plain => (p.ink.withValues(alpha: p.isDark ? .13 : .07), p.inkSoft),
      Tone.accent => (p.wash, p.isDark ? p.ink : p.accent),
      Tone.live => (p.sun, p.onSun),
      Tone.good => (p.tint(p.good), p.goodText),
      Tone.warn => (p.tint(p.warn, .22), p.warnText),
      Tone.bad => (p.tint(p.bad), p.badText),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          icon == null ? 10 : 8,
          4,
          10,
          4,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 15, color: ink, fill: 1),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.caption.copyWith(
                  color: ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A subject's colour and icon. Always sits beside the subject's name.
class SubjectMark extends StatelessWidget {
  const SubjectMark(this.subjectId, {super.key, this.size = 44});

  final String subjectId;
  final double size;

  @override
  Widget build(BuildContext context) {
    final look = SubjectLook.of(subjectId);
    return IconMark(
      look.icon,
      color: look.color,
      size: size,
      label: DirectoryStore.subject(subjectId).name,
    );
  }
}

/// An icon on a solid rounded tile.
class IconMark extends StatelessWidget {
  const IconMark(
    this.icon, {
    super.key,
    this.color,
    this.size = 44,
    this.label,
    this.quiet = false,
  });

  final IconData icon;

  /// Defaults to the role's accent.
  final Color? color;
  final double size;
  final String? label;

  /// A tinted tile with a coloured icon, for lists where solid tiles would
  /// shout.
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final fill = color ?? p.accent;
    final ink = quiet
        ? (color ?? p.accent)
        : fill.computeLuminance() > .34
        ? const Color(0xFF14171F)
        : Colors.white;
    return Semantics(
      label: label,
      child: SizedBox.square(
        dimension: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: quiet ? p.wash : fill,
            borderRadius: BorderRadius.circular(size * .32),
          ),
          child: Icon(icon, color: ink, size: size * .56, fill: 1),
        ),
      ),
    );
  }
}

/// Label and value pairs, one per line. A value too long to sit beside its
/// label goes under it.
class Facts extends StatelessWidget {
  const Facts(this.items, {super.key});

  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) => Rows(
    children: [
      for (final (label, value) in items)
        MergeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: OverflowBar(
              alignment: MainAxisAlignment.spaceBetween,
              spacing: 18,
              overflowSpacing: 3,
              children: [
                Text(label, style: context.type.small),
                Text(
                  value,
                  style: context.type.row.copyWith(fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

/// One number with its name. Place two or three in a [StatRow].
class Stat extends StatelessWidget {
  const Stat({
    super.key,
    required this.label,
    required this.value,
    this.detail,
    this.tone = Tone.plain,
    this.onTap,
  });

  final String label;

  /// Usually a [Text] or [CountUp] in `context.type.figure`.
  final String value;
  final String? detail;
  final Tone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final ink = switch (tone) {
      Tone.good => p.goodText,
      Tone.warn => p.warnText,
      Tone.bad => p.badText,
      _ => p.inkSoft,
    };
    final body = Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: type.small, maxLines: 2),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              value,
              maxLines: 1,
              style: type.figure.copyWith(fontSize: 30),
            ),
          ),
          if (detail != null) ...[
            const SizedBox(height: 3),
            Text(detail!, style: type.caption.copyWith(color: ink)),
          ],
        ],
      ),
    );
    return onTap == null
        ? MergeSemantics(child: body)
        : Pressable(onTap: onTap, child: body);
  }
}

/// Up to three [Stat]s side by side with hairlines between.
class StatRow extends StatelessWidget {
  const StatRow({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, child) in children.indexed) ...[
          if (i > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: VerticalDivider(width: 1, color: context.colors.line),
            ),
          Expanded(child: child),
        ],
      ],
    ),
  );
}

/// A quiet message inside a page: something to know, not something broken.
class Note extends StatelessWidget {
  const Note(
    this.text, {
    super.key,
    this.icon = Symbols.info_rounded,
    this.tone = Tone.accent,
    this.action,
    this.onAction,
  });

  final String text;
  final IconData icon;
  final Tone tone;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final (fill, ink) = switch (tone) {
      Tone.good => (p.tint(p.good), p.goodText),
      Tone.warn => (p.tint(p.warn, .2), p.warnText),
      Tone.bad => (p.tint(p.bad), p.badText),
      _ => (p.wash, p.accent),
    };
    return Panel(
      color: fill,
      radius: Corners.tile,
      padding: const EdgeInsets.fromLTRB(14, 13, 16, 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: ink, size: 22, fill: 1),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: context.type.small.copyWith(color: p.ink)),
                if (action != null) ...[
                  const SizedBox(height: 8),
                  AppButton(
                    action!,
                    small: true,
                    kind: ButtonKind.plain,
                    onPressed: onAction,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
