import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'desk_words.dart';
import 'loan_path.dart';

/// What a book is to one reader.
enum Standing {
  /// They have it.
  borrowed,

  /// It is kept for them at the desk.
  ready,

  /// They are in the queue for it.
  waiting,

  /// They can walk over and take it.
  onShelf,

  /// Every copy is out or promised to someone.
  allOut;

  static Standing of(LibraryStore library, String bookId, String personId) {
    if (loanOf(library, bookId, personId) != null) return borrowed;
    final held = library.reservationOf(bookId, personId);
    if (held != null) return held.ready ? ready : waiting;
    return library.available(bookId) > 0 ? onShelf : allOut;
  }

  /// The copy someone has out now, if they do.
  static Loan? loanOf(LibraryStore library, String bookId, String personId) =>
      library
          .loansOf(personId)
          .where((l) => l.isOut && l.bookId == bookId)
          .firstOrNull;
}

/// When the copy that would go to the person at [place] in the queue is due
/// back, or null when nobody can say yet.
DateTime? dueBackFor(LibraryStore library, String bookId, int place) => library
    .openLoans
    .where((l) => l.bookId == bookId)
    .skip(place - 1)
    .firstOrNull
    ?.dueOn;

/// Where the book is for one reader, in a headline and a line or two.
class ReaderStatus extends StatelessWidget {
  const ReaderStatus({super.key, required this.book, required this.personId});

  final Book book;
  final String personId;

  @override
  Widget build(BuildContext context) {
    context.select((SchoolClock c) => c.today);
    final library = context.watch<LibraryStore>();
    final p = context.colors;
    final type = context.type;
    final standing = Standing.of(library, book.id, personId);
    final loan = Standing.loanOf(library, book.id, personId);
    final (headline, detail) = _words(context, library, standing, loan);
    final late = loan != null && loan.daysLate(context.fmt.now) > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Swap(
          value: headline,
          child: Row(
            children: [
              if (late) ...[
                Icon(Symbols.error_rounded, fill: 1, color: p.badText),
                const SizedBox(width: 7),
              ],
              Expanded(
                child: Text(
                  headline,
                  style: type.title.copyWith(
                    fontSize: 25,
                    color: late ? p.badText : null,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 5),
        Text(detail, style: type.body),
        if (loan != null) ...[
          const SizedBox(height: 14),
          LoanPath(loan),
          if (!late)
            if (library.renewBlock(loan.id) case final block?)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Note('$block.', icon: Symbols.event_repeat_rounded),
              ),
        ],
        if (standing == Standing.waiting) ...[
          const SizedBox(height: 14),
          QueueLine(
            place: placeInLine(library, book.id, personId),
            of: library.queueFor(book.id).where((r) => !r.ready).length,
          ),
        ],
      ],
    );
  }

  (String, String) _words(
    BuildContext context,
    LibraryStore library,
    Standing standing,
    Loan? loan,
  ) {
    final fmt = context.fmt;
    switch (standing) {
      case Standing.borrowed:
        final due = fmt.weekday(loan!.dueOn);
        final late = loan.daysLate(fmt.now) > 0;
        return (
          loanWords(fmt, loan),
          late
              ? 'It was due $due. Take it to the library desk. The fine so far '
                    'is ${fmt.money(library.fineFor(loan))}.'
              : switch (loan.renewals) {
                  0 => 'Bring it back by $due.',
                  1 => 'Bring it back by $due. You have renewed it once.',
                  _ => 'Bring it back by $due. You have renewed it twice.',
                },
        );
      case Standing.ready:
        return ('Ready to collect', 'It is kept for you at the library desk.');
      case Standing.waiting:
        final place = placeInLine(library, book.id, personId);
        return (
          'You are ${ordinal(place)} in line',
          _backAgain(fmt, dueBackFor(library, book.id, place)),
        );
      case Standing.onShelf:
        return (
          'On the shelf',
          'Look for shelf ${book.shelf}, then take it to the desk to borrow it.',
        );
      case Standing.allOut:
        final queue = library.queueFor(book.id);
        final place = queue.where((r) => !r.ready).length + 1;
        final kept = queue.length + 1 - place;
        final gone = kept == 0 ? 'out' : 'taken';
        return (
          book.copies == 1 ? 'The only copy is $gone' : 'Every copy is $gone',
          [
            if (kept > 0) keptWords(kept, of: book),
            _backAgain(
              fmt,
              dueBackFor(library, book.id, place),
              it: kept == 0 ? 'It' : 'Another',
            ),
            if (place > 1)
              'You would be ${ordinal(place)} in line.'
            else
              kept == 0
                  ? 'Nobody is waiting for it.'
                  : 'You would be next in line.',
          ].join(' '),
        );
    }
  }

  String _backAgain(Fmt fmt, DateTime? due, {String it = 'It'}) =>
      switch (due) {
        null => 'There is no date for it yet.',
        _ when daysBetween(fmt.now, due) < 0 =>
          '$it is late coming back, so it could be any day.',
        _ => '$it is due back ${fmt.weekday(due)}.',
      };
}

/// Someone's place among the people still waiting, from 1.
int placeInLine(LibraryStore library, String bookId, String personId) =>
    library
        .queueFor(bookId)
        .where((r) => !r.ready)
        .toList()
        .indexWhere((r) => r.personId == personId) +
    1;

/// The queue as a row of people, seen from behind, with you picked out. It does
/// not say who the others are.
class QueueLine extends StatelessWidget {
  const QueueLine({super.key, required this.place, required this.of});

  final int place;
  final int of;

  static const _most = 9;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return ExcludeSemantics(
      child: Row(
        children: [
          for (var i = 1; i <= of && i <= _most; i++)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Icon(
                Symbols.person_rounded,
                fill: 1,
                size: i == place ? 34 : 26,
                color: i == place ? p.accent : p.ink.withValues(alpha: .22),
              ),
            ),
          if (of > _most)
            Text('and ${of - _most} more', style: context.type.caption),
        ],
      ),
    );
  }
}

/// The one thing a reader can do next with a book, or null when there is
/// nothing to do here.
Widget? readerAction(BuildContext context, Book book, String personId) {
  final library = context.watch<LibraryStore>();
  void act(void Function(LibraryStore) change) {
    change(context.read<LibraryStore>());
    Haptic.success(context);
  }

  switch (Standing.of(library, book.id, personId)) {
    case Standing.borrowed:
      final loan = Standing.loanOf(library, book.id, personId)!;
      final late = loan.daysLate(context.fmt.now) > 0;
      if (late || library.renewBlock(loan.id) != null) return null;
      final until = addDays(
        context.select((SchoolClock c) => c.today),
        LibraryStore.loanDays,
      );
      return AppButton(
        'Renew until ${context.fmt.shortDate(until)}',
        icon: Symbols.event_repeat_rounded,
        wide: true,
        onPressed: () => act((l) => l.renew(loan.id)),
      );
    case Standing.ready || Standing.waiting:
      final held = library.reservationOf(book.id, personId)!;
      return AppButton(
        held.ready ? 'I no longer need it' : 'Leave the queue',
        kind: ButtonKind.soft,
        wide: true,
        onPressed: () => giveUpReservation(context, held),
      );
    case Standing.onShelf || Standing.allOut:
      return AppButton(
        'Reserve',
        icon: Symbols.bookmark_add_rounded,
        wide: true,
        onPressed: () => act((l) => l.reserve(book.id, personId)),
      );
  }
}

/// Cancels a reservation, once they are sure, and passes the copy on to whoever
/// is next. Tells whether it was cancelled.
Future<bool> giveUpReservation(BuildContext context, Reservation held) async {
  final library = context.read<LibraryStore>();
  final title = library.book(held.bookId).title;
  final person = context.read<DirectoryStore>().person(held.personId);
  final me = context.read<SessionStore>().me.id;
  final mine = person.id == me;
  final goes = '$title goes to the next person waiting, or back on the shelf.';
  final sure = await switch (held) {
    Reservation(ready: false) => confirm(
      context,
      title: 'Leave the queue?',
      message: 'You lose your place in line for $title.',
      action: 'Leave the queue',
      cancel: 'Stay in line',
      danger: true,
    ),
    _ when mine => confirm(
      context,
      title: 'Give it up?',
      message: goes,
      action: 'Give it up',
      cancel: 'Keep it for me',
      danger: true,
    ),
    _ => confirm(
      context,
      title: 'Stop keeping it?',
      message: goes,
      action: 'Stop keeping it',
      cancel: 'Keep it for ${person.firstName}',
      danger: true,
    ),
  };
  if (sure) {
    library.cancelReservation(held.id, by: me);
  }
  return sure;
}
