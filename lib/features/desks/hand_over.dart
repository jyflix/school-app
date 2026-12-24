import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'book_reader.dart';
import 'desk_rows.dart';
import 'desk_words.dart';
import 'slip.dart';

/// Hands a kept book to the person who reserved it, which lends it to them.
Future<void> showHandOver(BuildContext context, Reservation held) => showSheet(
  context,
  title: context.read<LibraryStore>().book(held.bookId).title,
  message:
      'For ${nameAndClass(context, context.read<DirectoryStore>().person(held.personId))}',
  builder: (_) => _HandOver(held),
);

class _HandOver extends StatefulWidget {
  const _HandOver(this.held);

  final Reservation held;

  @override
  State<_HandOver> createState() => _HandOverState();
}

class _HandOverState extends State<_HandOver>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pause;
  bool _open = false;
  Loan? _loan;

  @override
  void initState() {
    super.initState();
    // The cover opens once the sheet is up.
    _pause = AnimationController(vsync: this, duration: Motion.slow)
      ..addStatusListener((s) {
        if (s.isCompleted) setState(() => _open = true);
      })
      ..forward();
  }

  @override
  void dispose() {
    _pause.dispose();
    super.dispose();
  }

  Future<void> _drop() async {
    final dropped = await giveUpReservation(context, widget.held);
    if (dropped && mounted) Navigator.pop(context);
  }

  void _lend() => setState(
    () => _loan = context.read<LibraryStore>().issue(
      widget.held.bookId,
      widget.held.personId,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final fmt = context.fmt;
    final held = widget.held;
    final loan = _loan;
    final book = library.book(held.bookId);
    final block = loan == null
        ? library.blockedReason(held.bookId, held.personId)
        : null;
    final until = addDays(
      context.watch<SchoolClock>().today,
      LibraryStore.loanDays,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DeskBook(
          book,
          open: (_open || context.calm) && block == null,
          dates: [
            for (final l in library.historyOf(book.id).reversed)
              if (l.id != loan?.id) l.dueOn,
          ],
          stamp: loan == null
              ? null
              : Stamp(
                  stampDate(fmt, loan.dueOn),
                  color: SlipInk.stamp,
                  size: 25,
                ),
        ),
        const SizedBox(height: 18),
        if (block != null)
          Note(
            '$block. Take one back before you hand this over.',
            tone: Tone.warn,
            icon: Symbols.block_rounded,
          )
        else
          Swap(
            value: loan,
            alignment: Alignment.center,
            child: loan == null
                ? AppButton(
                    'Lend until ${fmt.shortDate(until)}',
                    icon: Symbols.approval_rounded,
                    wide: true,
                    onPressed: _lend,
                  )
                : AppButton(
                    'Done',
                    kind: ButtonKind.soft,
                    wide: true,
                    onPressed: () => Navigator.pop(context),
                  ),
          ),
        Unfold(
          open: loan == null,
          child: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: AppButton(
              'They no longer need it',
              kind: ButtonKind.plain,
              wide: true,
              onPressed: _drop,
            ),
          ),
        ),
      ],
    );
  }
}
