import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'book_art.dart';
import 'book_look.dart';
import 'desk_search.dart';
import 'desk_words.dart';
import 'loan_slots.dart';
import 'slip.dart';

/// Lends a book: who, which one, and the stamp.
class LendPage extends StatefulWidget {
  const LendPage({
    super.key,
    required this.sides,
    required this.onTakeBackFrom,
    this.bookId,
  });

  /// The switch between lending and taking back.
  final Widget sides;
  final ValueChanged<Person> onTakeBackFrom;
  final String? bookId;

  @override
  State<LendPage> createState() => _LendPageState();
}

class _LendPageState extends State<LendPage> {
  late String? _bookId = widget.bookId;
  String? _personId;

  /// The loan just made. Set, the page shows what happened.
  Loan? _loan;

  void _set({String? person, String? book}) {
    FocusScope.of(context).unfocus();
    setState(() {
      _personId = person;
      _bookId = book;
      _loan = null;
    });
  }

  void _lend() => setState(
    () => _loan = context.read<LibraryStore>().issue(_bookId!, _personId!),
  );

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final person = _personId == null
        ? null
        : context.watch<DirectoryStore>().find(_personId!);
    final book = library.find(_bookId);
    final block = person == null || book == null || _loan != null
        ? null
        : library.blockedReason(book.id, person.id);
    return PageFrame(
      title: 'Desk',
      pinned: widget.sides,
      bottom: _bottom(context, person, book, block),
      children: [
        if (person == null) ...[
          _Heading(book == null ? 'Who is borrowing?' : 'Who is it for?'),
          BorrowerSearch(
            onPick: (p) => _set(person: p.id, book: _bookId),
            idle: book == null
                ? _Collecting(
                    onPick: (r) => _set(person: r.personId, book: r.bookId),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ] else
          _Borrower(
            person,
            onClear: _loan == null ? () => _set(book: _bookId) : null,
          ),
        if (book == null) ...[
          const SizedBox(height: 26),
          _Heading(
            person == null
                ? 'Which book?'
                : 'Which book for ${_short(person)}?',
          ),
          BookSearch(
            onPick: (b) => _set(person: _personId, book: b.id),
            idle: _Often(
              onPick: (b) => _set(person: _personId, book: b.id),
            ),
          ),
        ] else
          _OnTheDesk(
            key: ValueKey(book.id),
            book: book,
            person: person,
            block: block,
            loan: _loan,
            onClear: _loan == null ? () => _set(person: _personId) : null,
            onTakeBackFrom: widget.onTakeBackFrom,
          ),
      ],
    );
  }

  Widget? _bottom(
    BuildContext context,
    Person? person,
    Book? book,
    String? block,
  ) {
    if (person == null || book == null) return null;
    if (_loan != null) {
      return Row(
        spacing: 10,
        children: [
          Expanded(
            child: AppButton(
              'Another for ${_short(person)}',
              kind: ButtonKind.soft,
              onPressed: () => _set(person: person.id),
            ),
          ),
          Expanded(child: AppButton('Next reader', onPressed: () => _set())),
        ],
      );
    }
    final until = addDays(
      context.watch<SchoolClock>().today,
      LibraryStore.loanDays,
    );
    return AppButton(
      'Lend until ${context.fmt.shortDate(until)}',
      icon: Symbols.approval_rounded,
      wide: true,
      onPressed: block == null ? _lend : null,
    );
  }
}

String _short(Person person) =>
    person is Student ? person.firstName : person.displayName;

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 12),
    child: Semantics(
      header: true,
      child: Text(text, style: context.type.title),
    ),
  );
}

/// Books kept at the desk, ready to hand to the person who reserved them.
class _Collecting extends StatelessWidget {
  const _Collecting({required this.onPick});

  final ValueChanged<Reservation> onPick;

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final directory = context.watch<DirectoryStore>();
    final ready = library.reservations.where((r) => r.ready).toList();
    if (ready.isEmpty) return const SizedBox(width: double.infinity);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Coming to collect', style: context.type.caption),
          Rows(
            children: [
              for (final r in ready.take(3))
                PersonTile(
                  directory.person(r.personId),
                  subtitle: library.book(r.bookId).title,
                  onTap: () => onPick(r),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The books that go out most, one tap away.
class _Often extends StatelessWidget {
  const _Often({required this.onPick});

  final ValueChanged<Book> onPick;

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final often = [
      for (final p in library.popular(take: 12))
        if (library.available(p.book.id) > 0) p.book,
    ];
    if (often.isEmpty) return const SizedBox(width: double.infinity);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Often borrowed, and in today', style: context.type.caption),
          const SizedBox(height: 10),
          SizedBox(
            height: 132,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: often.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, i) => Pressable(
                onTap: () => onPick(often[i]),
                label: '${often[i].title} by ${often[i].author}',
                radius: 4,
                child: BookCover(often[i], width: 88),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Who is borrowing, and the places they have left.
class _Borrower extends StatelessWidget {
  const _Borrower(this.person, {required this.onClear});

  final Person person;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: PersonTile(
          person,
          subtitle:
              '${describe(context, person)}, card ${cardNumber(person.id)}',
        ),
      ),
      const SizedBox(width: 10),
      LoanSlots(person.id),
      if (onClear != null)
        RoundButton(
          icon: Symbols.close_rounded,
          label: 'Choose someone else',
          onTap: onClear,
          color: context.colors.inkFaint,
        ),
    ],
  );
}

/// The chosen book lying on the desk, and what can or cannot be done with it.
class _OnTheDesk extends StatelessWidget {
  const _OnTheDesk({
    super.key,
    required this.book,
    required this.person,
    required this.block,
    required this.loan,
    required this.onClear,
    required this.onTakeBackFrom,
  });

  final Book book;
  final Person? person;
  final String? block;
  final Loan? loan;
  final VoidCallback? onClear;
  final ValueChanged<Person> onTakeBackFrom;

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final fmt = context.fmt;
    final type = context.type;
    final person = this.person;
    final loan = this.loan;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 14),
        DeskBook(
          book,
          open: person != null && block == null,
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
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(book.title, style: type.heading),
                  Text(
                    '${book.author}, shelf ${book.shelf}',
                    style: type.small,
                  ),
                ],
              ),
            ),
            if (onClear != null)
              RoundButton(
                icon: Symbols.close_rounded,
                label: 'Choose another book',
                onTap: onClear,
                color: context.colors.inkFaint,
              ),
          ],
        ),
        if (loan != null && person != null)
          Reveal(
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Row(
                children: [
                  DrawnTick(size: 30, color: context.colors.goodText),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${_short(person)} has it until '
                      '${fmt.weekday(loan.dueOn)}.',
                      style: type.row,
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (block case final reason?)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: _Refusal(
              reason,
              book: book,
              person: person!,
              onTakeBackFrom: onTakeBackFrom,
            ),
          ),
      ],
    );
  }
}

/// Why this person cannot have this book, and what would help.
class _Refusal extends StatelessWidget {
  const _Refusal(
    this.reason, {
    required this.book,
    required this.person,
    required this.onTakeBackFrom,
  });

  final String reason;
  final Book book;
  final Person person;
  final ValueChanged<Person> onTakeBackFrom;

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final name = _short(person);
    final out = library.loansOf(person.id).where((l) => l.isOut).length;
    if (out >= LibraryStore.maxLoans) {
      return Note(
        '$name ${_lower(reason)}. That is the most anyone can have at once.',
        tone: Tone.warn,
        icon: Symbols.block_rounded,
        action: 'Take one back first',
        onAction: () => onTakeBackFrom(person),
      );
    }
    if (reason.startsWith('Already')) {
      return Note(
        '$name ${_lower(reason)}.',
        tone: Tone.warn,
        icon: Symbols.block_rounded,
      );
    }
    final waiting = library.reservationOf(book.id, person.id) != null;
    return Note(
      waiting
          ? '$reason. $name is already in the queue for it.'
          : '$reason. ${library.queueFor(book.id).isEmpty ? 'Nobody else is waiting for it.' : '${Fmt.count(library.queueFor(book.id).length, 'person', 'people')} waiting for it.'}',
      tone: Tone.warn,
      icon: Symbols.block_rounded,
      action: waiting ? null : 'Reserve it for $name',
      onAction: () => library.reserve(book.id, person.id),
    );
  }

  static String _lower(String text) =>
      text[0].toLowerCase() + text.substring(1);
}
