import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'book_art.dart';
import 'desk_words.dart';

/// True when text is large enough that tags and buttons need their own line.
bool hasLargeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 12.4;

/// Lets something run to both edges of the screen, past the page's margins.
class EdgeToEdge extends StatelessWidget {
  const EdgeToEdge({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.widthOf(context);
    return OverflowBox(
      minWidth: screen,
      maxWidth: screen,
      fit: OverflowBoxFit.deferToChild,
      child: child,
    );
  }
}

/// A [RowTile] whose tag or button moves under the words when text is large.
class RoomyRow extends StatelessWidget {
  const RoomyRow({
    super.key,
    required this.title,
    this.leading,
    this.subtitle,
    this.below,
    this.end,
    this.onTap,
    this.label,
  });

  final String title;
  final Widget? leading;
  final String? subtitle;

  /// Always under the subtitle.
  final Widget? below;

  /// On the right, or last under the words.
  final Widget? end;
  final VoidCallback? onTap;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final large = hasLargeText(context);
    final end = this.end;
    return RowTile(
      title: title,
      leading: leading,
      label: label,
      onTap: onTap,
      subtitleWidget: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (subtitle case final text?)
            WholeWords(text, style: context.type.small, maxLines: 3),
          if (below case final below?)
            Padding(padding: const EdgeInsets.only(top: 3), child: below),
          if (large && end != null)
            Padding(padding: const EdgeInsets.only(top: 7), child: end),
        ],
      ),
      trailing: large ? null : end,
    );
  }
}

/// How a loan stands, in a pill.
class LoanTag extends StatelessWidget {
  const LoanTag(this.loan, {super.key});

  final Loan loan;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final tone = loanTone(fmt, loan);
    return Tag(
      loanWords(fmt, loan),
      tone: tone,
      icon: switch (tone) {
        Tone.bad => Symbols.error_rounded,
        Tone.warn => Symbols.schedule_rounded,
        _ => null,
      },
    );
  }
}

/// A book in a list, led by its cover.
class BookRow extends StatelessWidget {
  const BookRow(
    this.book, {
    super.key,
    this.subtitle,
    this.below,
    this.end,
    this.onTap,
    this.leading,
  });

  final Book book;

  /// Defaults to the author.
  final String? subtitle;
  final Widget? below;
  final Widget? end;
  final VoidCallback? onTap;

  /// Replaces the plain cover, e.g. with one that can fly.
  final Widget? leading;

  static const cover = 42.0;

  @override
  Widget build(BuildContext context) => RoomyRow(
    leading: leading ?? BookCover(book, width: cover),
    title: book.title,
    subtitle: subtitle ?? book.author,
    below: below,
    end: end,
    onTap: onTap,
  );
}

/// Who a loan or reservation belongs to: `Leo Fernandes, Class 5A`.
String nameAndClass(BuildContext context, Person person) =>
    '${person.displayName}, ${describe(context, person)}';

/// How many copies are on the shelf, in a pill.
class CopiesTag extends StatelessWidget {
  const CopiesTag(this.book, {super.key});

  final Book book;

  @override
  Widget build(BuildContext context) {
    final free = context.select((LibraryStore l) => l.available(book.id));
    return free == 0
        ? const Tag('All out', icon: Symbols.do_not_disturb_on_rounded)
        : Tag(
            '$free of ${book.copies} in',
            tone: Tone.good,
            icon: Symbols.check_circle_rounded,
          );
  }
}
