import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/close_page.dart';
import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'add_book.dart';
import 'book_keeper.dart';
import 'book_look.dart';
import 'book_reader.dart';
import 'book_stage.dart';
import 'desk_words.dart';
import 'lending_desk.dart';
import 'loan_path.dart';

/// Everything about one book: its cover and copies, where it is, and what this
/// person can do about it.
class BookPage extends StatelessWidget {
  const BookPage(this.id, {super.key, this.place});

  final String id;

  /// The shelf it was taken from. See `openBook`.
  final String? place;

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final session = context.watch<SessionStore>();
    // "Due tomorrow" is due today after a night.
    context.select((SchoolClock c) => c.today);
    final book = library.find(id);
    if (book == null) return const _Missing();
    final me = session.me;
    final reads = me is Student || session.role == Role.teacher;
    final keeps = session.role == Role.librarian;
    final children = [
      switch (session.role) {
        Role.librarian => KeeperStatus(book),
        Role.parent => _ChildrenStatus(book),
        _ when reads => ReaderStatus(book: book, personId: me.id),
        _ => KeeperStatus(book),
      },
      _About(book, onChange: keeps ? () => _change(context, book) : null),
      if (keeps && !library.openLoans.any((l) => l.bookId == id))
        Padding(
          padding: const EdgeInsets.only(top: 18),
          child: AppButton(
            'Take it off the shelves',
            kind: ButtonKind.plain,
            onPressed: () => _remove(context, book),
          ),
        ),
    ];
    return PageFrame(
      title: book.title,
      subtitle: book.author,
      bottom: keeps
          ? _lend(context, library, book)
          : reads
          ? readerAction(context, book, me.id)
          : null,
      slivers: [
        SliverToBoxAdapter(child: BookStage(book, place: place)),
        PageFrame.gutter(
          context,
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 20),
                for (final (i, c) in children.indexed)
                  Reveal(order: i + 4, child: c),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget? _lend(BuildContext context, LibraryStore library, Book book) {
    final any =
        library.available(book.id) > 0 ||
        library.queueFor(book.id).any((r) => r.ready);
    return !any
        ? null
        : AppButton(
            'Lend this book',
            icon: Symbols.approval_rounded,
            wide: true,
            onPressed: () => context.push(LendingDesk(bookId: book.id)),
          );
  }
}

Future<void> _change(BuildContext context, Book book) async {
  final library = context.read<LibraryStore>();
  final changed = await context.push<Book>(AddBookPage(book: book));
  if (changed == null) return;
  final before = library.book(book.id);
  final got = library.changeBook(changed);
  if (!context.mounted) return;
  // Another copy goes to whoever is first in line, so a slip is worth undoing.
  final names = [
    for (final r in library.queueFor(book.id))
      if (got.contains(r.id)) library.directory.nameOf(r.personId),
  ];
  Toast.show(
    context,
    names.isEmpty ? 'Saved' : 'Saved. A copy is kept for ${Fmt.list(names)}',
    action: 'Undo',
    onAction: () => library.undoChange(before, got),
  );
}

Future<void> _remove(BuildContext context, Book book) async {
  final library = context.read<LibraryStore>();
  final waiting = library.queueFor(book.id).length;
  final sure = await confirm(
    context,
    title: 'Take ${book.title} off the shelves?',
    message: [
      'Nobody can find or borrow it any more.',
      if (waiting > 0)
        '${Fmt.count(waiting, 'reader')} who reserved it will be told.',
    ].join(' '),
    action: 'Take it off',
    cancel: 'Keep it',
    danger: true,
  );
  if (!sure || !context.mounted) return;
  Toast.show(context, '${book.title} is off the shelves');
  // Once the shelf is showing again, so it can be seen to go.
  await closeThen(context, () => library.removeBook(book.id));
}

class _Missing extends StatelessWidget {
  const _Missing();

  @override
  Widget build(BuildContext context) {
    final role = context.watch<SessionStore>().role;
    final shelf = [
      Feature.books,
      Feature.library,
    ].where((f) => f.roles.contains(role)).firstOrNull;
    return PageFrame(
      title: 'Book',
      children: [
        EmptyState(
          title: 'This book is not in the library',
          message: 'It may have been taken off the shelves for good.',
          moment: 1.25,
          action: shelf == null ? null : 'See all the books',
          onAction: shelf == null
              ? null
              : () {
                  Navigator.maybePop(context);
                  context.open(shelf);
                },
        ),
      ],
    );
  }
}

/// For parents: which of their children has the book, and how it stands.
class _ChildrenStatus extends StatelessWidget {
  const _ChildrenStatus(this.book);

  final Book book;

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final directory = context.watch<DirectoryStore>();
    final fmt = context.fmt;
    final type = context.type;
    final p = context.colors;
    final mine = [
      for (final c in directory.childrenOf(context.watch<SessionStore>().me.id))
        if (Standing.loanOf(library, book.id, c.id) case final loan?) (c, loan),
    ];
    if (mine.isEmpty) {
      return Text(
        library.available(book.id) > 0
            ? 'On the shelf at school, shelf ${book.shelf}.'
            : 'No copy is free at the moment.',
        style: type.title,
      );
    }
    return Column(
      spacing: 24,
      children: [
        for (final (child, loan) in mine)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Avatar(child, size: 48),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${child.firstName} has it', style: type.heading),
                        Text(
                          loanWords(fmt, loan),
                          style: type.row.copyWith(
                            color: loan.daysLate(fmt.now) > 0
                                ? p.badText
                                : p.inkSoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              LoanPath(loan),
              const SizedBox(height: 12),
              Text(
                loan.daysLate(fmt.now) > 0
                    ? 'The fine so far is ${fmt.money(library.fineFor(loan))}. '
                          'It stops when the book is handed in at the library '
                          'desk.'
                    : 'It goes back to the library by '
                          '${fmt.weekday(loan.dueOn)}.',
                style: type.body,
              ),
            ],
          ),
      ],
    );
  }
}

class _About extends StatelessWidget {
  const _About(this.book, {required this.onChange});

  final Book book;

  /// For whoever looks after the books.
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) => Section(
    title: 'About this book',
    action: onChange == null ? null : 'Change',
    onAction: onChange,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (book.blurb.isNotEmpty) ...[
          Text(book.blurb, style: context.type.body),
          const SizedBox(height: 8),
        ],
        Facts([
          ('Kind', book.genre.label),
          ('First published', '${book.year}'),
          ('Pages', '${book.pages}'),
          ('Shelf', book.shelf),
          ('Copies', '${book.copies}'),
        ]),
      ],
    ),
  );
}
