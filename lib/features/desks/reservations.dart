import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'book_art.dart';
import 'book_open.dart';
import 'book_reader.dart';
import 'desk_rows.dart';
import 'desk_words.dart';
import 'hand_over.dart';
import 'shelf_wood.dart';
import 'slip.dart';

/// Books people have asked for: your own, or for the librarian, everyone's.
class ReservationsPage extends StatelessWidget {
  const ReservationsPage({super.key});

  @override
  Widget build(BuildContext context) =>
      context.select((SessionStore s) => s.role) == Role.librarian
      ? const _EveryReservation()
      : const _MyReservations();
}

// For readers -----------------------------------------------------------------

class _MyReservations extends StatelessWidget {
  const _MyReservations();

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final me = context.watch<SessionStore>().me;
    final mine = library.reservations.where((r) => r.personId == me.id);
    final ready = mine.where((r) => r.ready).toList();
    final waiting = mine.where((r) => !r.ready).toList();
    return PageFrame(
      title: Feature.reservations.title,
      children: [
        if (mine.isEmpty)
          EmptyState(
            title: 'Nothing reserved',
            message:
                'Reserve a book and the desk keeps it for you as soon as a '
                'copy is in.',
            action: 'Find a book',
            onAction: () => context.open(Feature.library),
          ),
        for (final r in ready) _KeptForYou(r, name: me.displayName),
        if (waiting.isNotEmpty)
          Section(
            title: 'Still waiting',
            top: ready.isEmpty ? 6 : 30,
            child: Rows(
              indent: 72,
              children: [for (final r in waiting) _InLine(r)],
            ),
          ),
      ],
    );
  }
}

/// A book standing at the desk with a slip in it that has your name on.
class _KeptForYou extends StatelessWidget {
  const _KeptForYou(this.held, {required this.name});

  final Reservation held;
  final String name;

  @override
  Widget build(BuildContext context) {
    final book = context.watch<LibraryStore>().book(held.bookId);
    final type = context.type;
    return Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Pressable(
                  onTap: () => openBook(context, book, place: 'kept'),
                  label: book.title,
                  excludeChildSemantics: true,
                  radius: 5,
                  child: Column(
                    children: [
                      _NameSlip(name),
                      BookHero(
                        place: 'kept',
                        book: book,
                        child: BookCover(book, width: 112),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Ready to collect', style: type.title),
                        const SizedBox(height: 4),
                        Text(
                          'Collect it from the library desk.',
                          style: type.body,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Board(),
          Align(
            alignment: Alignment.centerLeft,
            child: AppButton(
              'I no longer need it',
              kind: ButtonKind.plain,
              small: true,
              onPressed: () => giveUpReservation(context, held),
            ),
          ),
        ],
      ),
    );
  }
}

/// The top of a paper slip tucked into a book, with a name on it.
class _NameSlip extends StatelessWidget {
  const _NameSlip(this.name);

  final String name;

  @override
  Widget build(BuildContext context) => Container(
    width: 78,
    padding: const EdgeInsets.fromLTRB(6, 6, 6, 5),
    decoration: const BoxDecoration(
      color: SlipInk.paper,
      borderRadius: BorderRadius.vertical(top: Radius.circular(3)),
      border: Border(bottom: BorderSide(color: SlipInk.rule)),
    ),
    child: Text(
      name,
      textAlign: TextAlign.center,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      textScaler: TextScaler.noScaling,
      style: context.type.number.copyWith(
        fontSize: 12.5,
        height: 1.1,
        color: SlipInk.stamp,
      ),
    ),
  );
}

class _InLine extends StatelessWidget {
  const _InLine(this.held);

  final Reservation held;

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final book = library.book(held.bookId);
    final fmt = context.fmt;
    final type = context.type;
    final place = placeInLine(library, book.id, held.personId);
    final due = dueBackFor(library, book.id, place);
    return Row(
      children: [
        Expanded(
          child: Pressable(
            onTap: () => openBook(context, book, place: 'line'),
            dip: .985,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BookHero(
                    place: 'line',
                    book: book,
                    child: BookCover(book, width: 58),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(book.title, style: type.row),
                        const SizedBox(height: 2),
                        Text('${ordinal(place)} in line', style: type.heading),
                        if (due != null)
                          Text(
                            daysBetween(fmt.now, due) < 0
                                ? 'Late coming back'
                                : 'Due back ${fmt.dayInline(due)}',
                            style: type.small,
                          ),
                        const SizedBox(height: 4),
                        QueueLine(
                          place: place,
                          of: library
                              .queueFor(book.id)
                              .where((r) => !r.ready)
                              .length,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        RoundButton(
          icon: Symbols.close_rounded,
          label: 'Leave the queue for ${book.title}',
          color: context.colors.inkFaint,
          onTap: () => giveUpReservation(context, held),
        ),
      ],
    );
  }
}

// For the librarian -----------------------------------------------------------

class _EveryReservation extends StatelessWidget {
  const _EveryReservation();

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final all = library.reservations;
    final ready = all.where((r) => r.ready).toList();
    final waiting = all.where((r) => !r.ready).toList();
    return PageFrame(
      title: Feature.reservations.title,
      children: [
        if (all.isEmpty)
          const EmptyState(
            title: 'No reservations',
            message: 'When a reader reserves a book, it shows up here.',
          ),
        if (ready.isNotEmpty)
          Section(
            title: 'Ready to collect',
            top: 6,
            child: Rows(
              indent: 56,
              children: [for (final r in ready) ReadyRow(r)],
            ),
          ),
        if (waiting.isNotEmpty)
          Section(
            title: 'Still waiting',
            top: ready.isEmpty ? 6 : 30,
            child: Column(
              children: [
                for (final id in {for (final r in waiting) r.bookId})
                  _Queue(library.book(id)),
              ],
            ),
          ),
      ],
    );
  }
}

/// A kept book and who it is for, with a button to hand it over.
class ReadyRow extends StatelessWidget {
  const ReadyRow(this.held, {super.key});

  final Reservation held;

  @override
  Widget build(BuildContext context) {
    final book = context.watch<LibraryStore>().book(held.bookId);
    final person = context.watch<DirectoryStore>().person(held.personId);
    return BookRow(
      book,
      subtitle: 'For ${nameAndClass(context, person)}',
      end: AppButton(
        'Hand over',
        small: true,
        kind: ButtonKind.soft,
        onPressed: () => showHandOver(context, held),
      ),
    );
  }
}

/// Everyone waiting for one book, in the order they asked.
class _Queue extends StatelessWidget {
  const _Queue(this.book);

  final Book book;

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final directory = context.watch<DirectoryStore>();
    final fmt = context.fmt;
    final line = library.queueFor(book.id).where((r) => !r.ready).toList();
    final due = dueBackFor(library, book.id, 1);
    return Column(
      children: [
        BookRow(
          book,
          subtitle: due == null
              ? 'Shelf ${book.shelf}'
              : daysBetween(fmt.now, due) < 0
              ? 'Late coming back, since ${fmt.shortDate(due)}'
              : 'Next copy due back ${fmt.dayInline(due)}',
          onTap: () => openBook(context, book, place: 'queue'),
          leading: BookHero(
            place: 'queue',
            book: book,
            child: BookCover(book, width: BookRow.cover),
          ),
        ),
        for (final (i, r) in line.indexed)
          Padding(
            padding: const EdgeInsets.only(left: 6, bottom: 12),
            child: Row(
              children: [
                SizedBox(
                  width: 30,
                  child: Text(
                    '${i + 1}',
                    textAlign: TextAlign.center,
                    style: context.type.number,
                  ),
                ),
                const SizedBox(width: 20),
                Avatar(directory.person(r.personId), size: 34),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    nameAndClass(context, directory.person(r.personId)),
                    style: context.type.body,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
