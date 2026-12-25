import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'book_art.dart';
import 'book_open.dart';
import 'desk_words.dart';
import 'library_card.dart';
import 'shelf_wood.dart';
import 'slip.dart';

/// The books someone has out, facing forward on a shelf of their own, each with
/// the day it is due and a way to keep it longer.
class BorrowedShelf extends StatefulWidget {
  const BorrowedShelf({super.key});

  static const _cover = 118.0;
  static const _height = _cover * 1.5;

  @override
  State<BorrowedShelf> createState() => _BorrowedShelfState();
}

class _BorrowedShelfState extends State<BorrowedShelf> {
  /// The loans as they stood when the page opened, soonest due first. One that
  /// is renewed stays where it is, under the finger that renewed it.
  final _order = <String>[];

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final me = context.watch<SessionStore>().me;
    final side = PageFrame.margin(context);
    final loans = library.loansOf(me.id);
    final out = loans.where((l) => l.isOut).toList();
    for (final l in out) {
      if (!_order.contains(l.id)) _order.add(l.id);
    }
    out.sort((a, b) => _order.indexOf(a.id).compareTo(_order.indexOf(b.id)));
    final read = loans.where((l) => !l.isOut).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: side),
          child: Section(
            title: 'You have',
            top: 4,
            action: read.isEmpty ? null : 'Read before',
            onAction: () => showLibraryCard(context, me),
            child: out.isEmpty
                ? Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Text(
                      'Nothing out at the moment. You can have '
                      '${LibraryStore.maxLoans} books at once, for '
                      '${LibraryStore.loanDays} days each.',
                      style: context.type.body,
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
        if (out.isNotEmpty)
          Stack(
            children: [
              const Positioned(
                left: 0,
                right: 0,
                top: BorrowedShelf._height + 6,
                child: Board(),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: side),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 26,
                  children: [
                    for (final (i, l) in out.indexed)
                      Reveal(
                        order: i + 1,
                        from: const Offset(0, 26),
                        child: _Borrowed(l, key: ValueKey(l.id)),
                      ),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _Borrowed extends StatelessWidget {
  const _Borrowed(this.loan, {super.key});

  final Loan loan;

  static const _width = 140.0;

  @override
  Widget build(BuildContext context) {
    context.select((SchoolClock c) => c.today);
    final library = context.watch<LibraryStore>();
    final book = library.book(loan.bookId);
    final fmt = context.fmt;
    final words = loanWords(fmt, loan);
    final p = context.colors;
    return SizedBox(
      width: _width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 6),
          Pressable(
            onTap: () => openBook(context, book, place: 'mine'),
            label: '${book.title}, $words',
            excludeChildSemantics: true,
            radius: 5,
            child: BookHero(
              place: 'mine',
              book: book,
              child: BookCover(book, width: BorrowedShelf._cover),
            ),
          ),
          SizedBox(
            height: Wood.board,
            child: Align(
              alignment: const Alignment(-1, -.75),
              child: ExcludeSemantics(
                child: Swap(
                  value: loan.dueOn,
                  child: ShelfTab(
                    stampDate(fmt, loan.dueOn),
                    ink: SlipInk.stamp,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Swap(
            value: words,
            child: Text(
              words,
              style: context.type.row.copyWith(
                color: switch (loanTone(fmt, loan)) {
                  Tone.bad => p.badText,
                  Tone.warn => p.warnText,
                  _ => null,
                },
              ),
            ),
          ),
          const SizedBox(height: 6),
          _Renew(loan),
        ],
      ),
    );
  }
}

/// Renews a loan, or says why it cannot be renewed.
class _Renew extends StatelessWidget {
  const _Renew(this.loan);

  final Loan loan;

  @override
  Widget build(BuildContext context) {
    context.select((SchoolClock c) => c.today);
    final library = context.watch<LibraryStore>();
    final small = context.type.small;
    if (loan.daysLate(context.fmt.now) > 0) {
      return Text(
        'Bring it to the desk. The fine is '
        '${context.fmt.money(library.fineFor(loan))} so far.',
        style: small,
      );
    }
    final block = library.renewBlock(loan.id);
    return AnimatedSwitcher(
      duration: context.motion(Motion.base),
      transitionBuilder: crossFade,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topLeft,
        children: [...previous, ?current],
      ),
      child: block != null
          ? Text(block, key: const ValueKey('no'), style: small)
          : AppButton(
              'Renew',
              key: const ValueKey('yes'),
              small: true,
              kind: ButtonKind.soft,
              onPressed: () {
                context.read<LibraryStore>().renew(loan.id);
                Haptic.success(context);
              },
            ),
    );
  }
}
