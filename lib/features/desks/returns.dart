import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'book_art.dart';
import 'desk_rows.dart';
import 'desk_search.dart';
import 'desk_words.dart';
import 'take_back.dart';

/// Every book that is out, soonest due first, ready to be taken back.
class ReturnsPage extends StatefulWidget {
  const ReturnsPage({super.key, required this.sides, this.from});

  /// The switch between lending and taking back.
  final Widget sides;

  /// Starts with this person's books.
  final Person? from;

  @override
  State<ReturnsPage> createState() => _ReturnsPageState();
}

class _ReturnsPageState extends State<ReturnsPage> {
  late final _search = TextEditingController(text: widget.from?.displayName);

  /// Loans taken back a moment ago, as they were. They stay in the list, ticked
  /// off, so a slip of the finger can be undone.
  final _justBack = <String, Loan>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A moment ago ends when the desk is left.
    if (!TickerMode.valuesOf(context).enabled) _justBack.clear();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _takeBack(Loan loan) {
    final library = context.read<LibraryStore>();
    final simple =
        loan.daysLate(context.fmt.now) == 0 &&
        library.queueFor(loan.bookId).every((r) => r.ready);
    if (!simple) {
      showTakeBack(context, loan);
      return;
    }
    library.returnBook(loan.id);
    Haptic.success(context);
    setState(() => _justBack[loan.id] = loan);
  }

  void _undo(Loan before) {
    context.read<LibraryStore>().undoReturn(before);
    setState(() => _justBack.remove(before.id));
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final directory = context.watch<DirectoryStore>();
    final out = library.openLoans;
    final q = _search.text.trim().toLowerCase();
    final shown = [
      for (final l in [
        ...out,
        ..._justBack.values.where(library.canUndoReturn),
      ])
        if (q.isEmpty ||
            library.book(l.bookId).title.toLowerCase().contains(q) ||
            library.book(l.bookId).author.toLowerCase().contains(q) ||
            matchesPerson(directory.person(l.personId), q))
          l,
    ]..sort((a, b) => a.dueOn.compareTo(b.dueOn));
    final late = library.overdue.length;
    return PageFrame(
      title: 'Desk',
      pinned: widget.sides,
      slivers: [
        PageFrame.gutter(
          context,
          sliver: SliverList.separated(
            itemCount: shown.length,
            separatorBuilder: (_, _) =>
                Divider(indent: 56, height: 1, color: context.colors.line),
            itemBuilder: (context, i) => _ReturnRow(
              key: ValueKey(shown[i].id),
              loan: shown[i],
              isBack: _justBack.containsKey(shown[i].id),
              onTakeBack: () => _takeBack(shown[i]),
              onUndo: () => _undo(shown[i]),
            ),
          ),
        ),
      ],
      children: [
        const SizedBox(height: 4),
        SearchField(
          hint: 'Book, name or card number',
          controller: _search,
          onChanged: (_) => setState(() {}),
        ),
        if (q.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              '${Fmt.count(out.length, 'book')} out, '
              '${late == 0 ? 'none of them late' : '$late late'}. '
              'Soonest due first.',
              style: context.type.small,
            ),
          ),
        const SizedBox(height: 4),
        if (shown.isEmpty)
          EmptyState(
            title: q.isEmpty ? 'Every book is in' : 'No book out matches that',
            message: q.isEmpty
                ? 'Books you lend show up here.'
                : 'Check the spelling, or look for the title instead.',
            moment: q.isEmpty ? .3 : 1.25,
          ),
      ],
    );
  }
}

class _ReturnRow extends StatelessWidget {
  const _ReturnRow({
    super.key,
    required this.loan,
    required this.isBack,
    required this.onTakeBack,
    required this.onUndo,
  });

  final Loan loan;
  final bool isBack;
  final VoidCallback onTakeBack;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final book = library.book(loan.bookId);
    final person = context.watch<DirectoryStore>().person(loan.personId);
    final p = context.colors;
    final fmt = context.fmt;
    final small = context.type.small;
    final tone = loanTone(fmt, loan);
    return BookRow(
      book,
      leading: AnimatedOpacity(
        duration: context.motion(Motion.base),
        opacity: isBack ? .4 : 1,
        child: BookCover(book, width: BookRow.cover),
      ),
      subtitle: nameAndClass(context, person),
      below: Swap(
        value: isBack,
        child: isBack
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DrawnTick(size: 20, width: 2.6, color: p.goodText),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      'Back on shelf ${book.shelf}',
                      style: small.copyWith(
                        color: p.goodText,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              )
            : Text(
                loanWords(fmt, loan),
                style: small.copyWith(
                  fontWeight: FontWeight.w600,
                  color: switch (tone) {
                    Tone.bad => p.badText,
                    Tone.warn => p.warnText,
                    _ => p.inkSoft,
                  },
                ),
              ),
      ),
      end: isBack
          ? AppButton(
              'Undo',
              small: true,
              kind: ButtonKind.plain,
              onPressed: onUndo,
            )
          : AppButton(
              'Take back',
              small: true,
              kind: ButtonKind.soft,
              onPressed: onTakeBack,
            ),
    );
  }
}
