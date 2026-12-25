import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'desk_rows.dart';
import 'desk_words.dart';
import 'slip.dart';

/// Opens the slip of a loan to take the book back: how late it is, what is owed,
/// and who to keep it for.
Future<void> showTakeBack(BuildContext context, Loan loan) {
  final person = context.read<DirectoryStore>().person(loan.personId);
  return showSheet(
    context,
    title: context.read<LibraryStore>().book(loan.bookId).title,
    message: 'From ${nameAndClass(context, person)}',
    builder: (_) => _TakeBack(loan),
  );
}

class _TakeBack extends StatefulWidget {
  const _TakeBack(this.loan);

  final Loan loan;

  @override
  State<_TakeBack> createState() => _TakeBackState();
}

class _TakeBackState extends State<_TakeBack> {
  bool _done = false;

  /// Who the book is kept for. Looked up before it comes back, because then
  /// they are no longer waiting.
  late final Person? _next = _firstWaiting();

  Person? _firstWaiting() {
    final next = context
        .read<LibraryStore>()
        .queueFor(widget.loan.bookId)
        .where((r) => !r.ready)
        .firstOrNull;
    return next == null
        ? null
        : context.read<DirectoryStore>().person(next.personId);
  }

  void _return() {
    context.read<LibraryStore>().returnBook(widget.loan.id);
    setState(() => _done = true);
  }

  void _undo() {
    context.read<LibraryStore>().undoReturn(widget.loan);
    setState(() => _done = false);
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final loan = widget.loan;
    final book = library.book(loan.bookId);
    final fmt = context.fmt;
    final type = context.type;
    final p = context.colors;
    final late = loan.daysLate(fmt.now);
    final next = _next;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DueSlip(
              dates: [
                for (final l in library.historyOf(book.id).reversed)
                  if (l.id != loan.id) l.dueOn,
              ],
              top: _Stamped(loan: loan, back: _done),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 4),
                  if (late > 0) ...[
                    Text(
                      '${Fmt.count(late, 'day')} late',
                      style: type.heading.copyWith(color: p.badText),
                    ),
                    const SizedBox(height: 14),
                    Text('Fine', style: type.small),
                    FittedBox(
                      child: CountUp(
                        library.fineFor(loan),
                        style: type.figure,
                        format: fmt.money,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${fmt.money(LibraryStore.finePerDay)} a day',
                      style: type.caption,
                    ),
                  ] else ...[
                    Text(
                      'On time',
                      style: type.heading.copyWith(color: p.goodText),
                    ),
                    const SizedBox(height: 4),
                    Text('Due ${fmt.dayInline(loan.dueOn)}', style: type.small),
                    const SizedBox(height: 14),
                    Text('No fine', style: type.body),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Resize(
          child: next != null
              ? Note(
                  _done
                      ? 'Keep it at the desk for ${nameAndClass(context, next)}. '
                            'They have a notification that it is ready.'
                      : 'Keep it for ${nameAndClass(context, next)}. '
                            'They are next in line.',
                  icon: Symbols.bookmark_rounded,
                )
              : _done
              ? Note(
                  'Put it back on shelf ${book.shelf}.',
                  tone: Tone.good,
                  icon: Symbols.shelves_rounded,
                )
              : const SizedBox(width: double.infinity),
        ),
        const SizedBox(height: 16),
        Swap(
          value: _done,
          alignment: Alignment.center,
          child: _done
              ? Row(
                  children: [
                    if (library.canUndoReturn(loan))
                      Expanded(
                        child: AppButton(
                          'Undo',
                          kind: ButtonKind.plain,
                          wide: true,
                          onPressed: _undo,
                        ),
                      ),
                    Expanded(
                      child: AppButton(
                        'Done',
                        kind: ButtonKind.soft,
                        wide: true,
                        onPressed: () => Navigator.pop(context),
                      ),
                    ),
                  ],
                )
              : AppButton(
                  late > 0 ? 'Fine paid, take it back' : 'Take it back',
                  wide: true,
                  onPressed: _return,
                ),
        ),
      ],
    );
  }
}

/// The due date already on the slip, and BACK on top once the book is in.
class _Stamped extends StatelessWidget {
  const _Stamped({required this.loan, required this.back});

  final Loan loan;
  final bool back;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        Transform.translate(
          offset: const Offset(-10, -16),
          child: Transform.rotate(
            angle: -.06,
            child: Text(
              stampDate(fmt, loan.dueOn),
              textScaler: TextScaler.noScaling,
              style: context.type.number.copyWith(
                fontSize: 21,
                letterSpacing: 1,
                color: SlipInk.stamp.withValues(alpha: back ? .45 : .9),
              ),
            ),
          ),
        ),
        if (back)
          Transform.translate(
            offset: const Offset(6, 12),
            child: Stamp(
              'BACK',
              detail: stampDate(fmt, fmt.now),
              color: SlipInk.stamp,
              size: 24,
            ),
          ),
      ],
    );
  }
}
