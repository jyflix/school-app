import '../models/models.dart';
import 'directory_store.dart';
import 'inbox_store.dart';
import 'store.dart';

class LibraryStore extends SchoolStore {
  LibraryStore(
    super.clock, {
    required this.directory,
    required this.inbox,
    required List<Book> books,
    required List<Loan> loans,
    required List<Reservation> reservations,
  }) : _books = {for (final b in books) b.id: b},
       _loans = [...loans],
       _reservations = [...reservations];

  final DirectoryStore directory;
  final InboxStore inbox;

  static const loanDays = 14;
  static const maxRenewals = 2;
  static const maxLoans = 4;

  /// Late fee per day, in minor units.
  static const finePerDay = 25;

  Map<String, Book> _books;
  List<Loan> _loans;
  List<Reservation> _reservations;

  // Books --------------------------------------------------------------------

  List<Book> get books =>
      _books.values.toList()..sort((a, b) => a.title.compareTo(b.title));
  Book book(String id) => _books[id]!;

  List<Book> search(String query, {Genre? genre}) {
    final q = query.trim().toLowerCase();
    return books
        .where((b) => genre == null || b.genre == genre)
        .where(
          (b) =>
              q.isEmpty ||
              b.title.toLowerCase().contains(q) ||
              b.author.toLowerCase().contains(q),
        )
        .toList();
  }

  /// Copies on the shelf that nobody has a claim on.
  int available(String bookId) {
    final out = _loans.where((l) => l.bookId == bookId && l.isOut).length;
    final held = _reservations
        .where((r) => r.bookId == bookId && r.ready)
        .length;
    final free = book(bookId).copies - out - held;
    return free < 0 ? 0 : free;
  }

  /// Most borrowed first.
  List<({Book book, int times})> popular({int take = 5}) {
    final counts = <String, int>{};
    for (final l in _loans) {
      counts[l.bookId] = (counts[l.bookId] ?? 0) + 1;
    }
    final all = [
      for (final e in counts.entries) (book: book(e.key), times: e.value),
    ]..sort((a, b) => b.times.compareTo(a.times));
    return all.take(take).toList();
  }

  void addBook({
    required String title,
    required String author,
    required Genre genre,
    required int year,
    required int pages,
    required String shelf,
    required int copies,
    String blurb = '',
  }) {
    final b = Book(
      id: newId('book'),
      title: title,
      author: author,
      genre: genre,
      year: year,
      pages: pages,
      shelf: shelf,
      copies: copies,
      blurb: blurb,
    );
    commit(() => _books = {..._books, b.id: b});
  }

  // Loans --------------------------------------------------------------------

  Loan? loan(String id) => _loans.where((l) => l.id == id).firstOrNull;

  /// Everything someone has borrowed: books still out first, then history.
  List<Loan> loansOf(String personId) =>
      _loans.where((l) => l.personId == personId).toList()..sort((a, b) {
        if (a.isOut != b.isOut) return a.isOut ? -1 : 1;
        return a.isOut
            ? a.dueOn.compareTo(b.dueOn)
            : b.returnedOn!.compareTo(a.returnedOn!);
      });

  /// Books currently out, soonest due first.
  List<Loan> get openLoans =>
      _loans.where((l) => l.isOut).toList()
        ..sort((a, b) => a.dueOn.compareTo(b.dueOn));

  List<Loan> get overdue =>
      openLoans.where((l) => l.daysLate(now) > 0).toList();

  int issuedOn(DateTime date) =>
      _loans.where((l) => sameDay(l.issuedOn, date)).length;
  int returnedOn(DateTime date) => _loans
      .where((l) => l.returnedOn != null && sameDay(l.returnedOn!, date))
      .length;

  /// Everything lent or taken back on a date, latest first.
  List<Loan> activityOn(DateTime date) =>
      _loans
          .where(
            (l) =>
                sameDay(l.issuedOn, date) ||
                (l.returnedOn != null && sameDay(l.returnedOn!, date)),
          )
          .toList()
        ..sort(
          (a, b) => (b.returnedOn ?? b.issuedOn).compareTo(
            a.returnedOn ?? a.issuedOn,
          ),
        );

  /// Every time a book has been out, latest first.
  List<Loan> historyOf(String bookId) =>
      _loans.where((l) => l.bookId == bookId).toList()
        ..sort((a, b) => b.issuedOn.compareTo(a.issuedOn));

  int fineFor(Loan loan) => loan.daysLate(now) * finePerDay;

  /// Why someone cannot borrow a book right now, or null when they can.
  String? blockedReason(String bookId, String personId) {
    final out = loansOf(personId).where((l) => l.isOut).toList();
    if (out.any((l) => l.bookId == bookId)) return 'Already has this book';
    if (out.length >= maxLoans) return 'Has $maxLoans books out already';
    final held = _reservations.any(
      (r) => r.bookId == bookId && r.personId == personId && r.ready,
    );
    if (!held && available(bookId) == 0) return 'No copies on the shelf';
    return null;
  }

  Loan? issue(String bookId, String personId) {
    if (blockedReason(bookId, personId) != null) return null;
    final reserved = reservationOf(bookId, personId);
    final l = Loan(
      id: newId('loan'),
      bookId: bookId,
      personId: personId,
      issuedOn: now,
      dueOn: addDays(clock.today, loanDays),
    );
    commit(() {
      _loans = [l, ..._loans];
      _reservations = _reservations.where((r) => r != reserved).toList();
    });
    if (reserved != null) inbox.withdraw(reserved.id);
    inbox.notify(
      [personId],
      kind: AlertKind.library,
      title: 'Enjoy ${book(bookId).title}',
      body: 'Bring it back within $loanDays days.',
      link: 'library:$bookId',
    );
    return l;
  }

  /// Checks a book back in and passes it to the next person waiting.
  Loan? returnBook(String loanId) {
    final l = loan(loanId);
    if (l == null || !l.isOut) return null;
    final fine = fineFor(l);
    commit(
      () => _loans = replaceWhere(
        _loans,
        (l) => l.id == loanId,
        (l) => l.copyWith(returnedOn: now, fine: fine),
      ),
    );
    inbox.withdraw(loanId);
    _holdForNext(l.bookId);
    return loan(loanId);
  }

  /// Whether a book taken back can still go back out to who had it. Not once
  /// its copy has gone to someone else.
  bool canUndoReturn(Loan before) =>
      loan(before.id)?.isOut == false &&
      available(before.bookId) > 0 &&
      blockedReason(before.bookId, before.personId) == null;

  /// Puts a loan back as it was, after the wrong book was taken back.
  void undoReturn(Loan before) {
    if (!canUndoReturn(before)) return;
    commit(
      () => _loans = replaceWhere(
        _loans,
        (l) => l.id == before.id,
        (_) => before,
      ),
    );
  }

  /// Why a loan cannot be renewed, or null when it can.
  String? renewBlock(String loanId) {
    final l = loan(loanId);
    if (l == null || !l.isOut) return 'This book is already back';
    if (l.renewals >= maxRenewals) return 'Renewed $maxRenewals times already';
    if (queueFor(l.bookId).any((r) => !r.ready)) {
      return 'Someone else is waiting for it';
    }
    // Renewing the same day would use up a renewal and gain nothing.
    if (!addDays(clock.today, loanDays).isAfter(l.dueOn)) {
      return 'You can renew it from tomorrow';
    }
    return null;
  }

  /// Extends a loan. Returns why not, or null when it worked.
  String? renew(String loanId) {
    final block = renewBlock(loanId);
    if (block != null) return block;
    commit(
      () => _loans = replaceWhere(
        _loans,
        (l) => l.id == loanId,
        (l) => l.copyWith(
          dueOn: addDays(clock.today, loanDays),
          renewals: l.renewals + 1,
        ),
      ),
    );
    return null;
  }

  void remindOverdue(Iterable<String> loanIds) {
    for (final id in loanIds) {
      final l = loan(id);
      final late = l?.daysLate(now) ?? 0;
      if (l == null || !l.isOut || late == 0) continue;
      final p = directory.person(l.personId);
      void tell(Iterable<String> ids, String title) => inbox.notify(
        ids,
        kind: AlertKind.library,
        title: title,
        body:
            '${book(l.bookId).title}, $late ${late == 1 ? 'day' : 'days'} late.',
        link: 'library:${l.bookId}',
        about: l.id,
      );
      // One reminder at a time, with the days as they are now.
      inbox.withdraw(l.id);
      tell([p.id], 'Library book overdue');
      if (p is Student) {
        tell(p.guardianIds, "${p.firstName}'s library book is overdue");
      }
    }
  }

  /// Whether the reader has been reminded of a late book today.
  bool remindedToday(Loan loan) => inbox
      .forPerson(loan.personId)
      .any((a) => a.about == loan.id && sameDay(a.at, now));

  // Reservations -------------------------------------------------------------

  List<Reservation> get reservations =>
      [..._reservations]..sort((a, b) => a.at.compareTo(b.at));

  /// People waiting for a book, first come first served.
  List<Reservation> queueFor(String bookId) =>
      reservations.where((r) => r.bookId == bookId).toList();

  Reservation? reservationOf(String bookId, String personId) =>
      queueFor(bookId).where((r) => r.personId == personId).firstOrNull;

  /// Reserves a book. It is held straight away when a copy is on the shelf.
  /// Readers hear about it when the librarian does it for them, and the
  /// librarian when they do it themselves.
  void reserve(String bookId, String personId, {String? by}) {
    if (reservationOf(bookId, personId) != null) return;
    final r = Reservation(
      id: newId('res'),
      bookId: bookId,
      personId: personId,
      at: now,
      ready: available(bookId) > 0,
    );
    commit(() => _reservations = [..._reservations, r]);
    final own = by == null || by == personId;
    inbox.notify(
      [own ? directory.firstWithRole(Role.librarian).id : personId],
      kind: AlertKind.library,
      title: own
          ? '${directory.nameOf(personId)} reserved a book'
          : '${book(bookId).title} is reserved for you',
      body: own
          ? book(bookId).title
          : r.ready
          ? 'Pick it up from the library desk.'
          : 'You will hear when a copy is in.',
      link: own ? 'reservations' : 'library:$bookId',
      about: r.id,
    );
  }

  /// Gives a reservation up. A copy that was kept goes to the next person
  /// waiting, and the reader hears about it when someone else decided.
  void cancelReservation(String id, {required String by}) {
    final r = _reservations.where((r) => r.id == id).firstOrNull;
    if (r == null) return;
    commit(
      () => _reservations = _reservations.where((r) => r.id != id).toList(),
    );
    inbox.withdraw(id);
    if (by != r.personId) {
      inbox.notify(
        [r.personId],
        kind: AlertKind.library,
        title: '${book(r.bookId).title} is no longer kept for you',
        body: 'Reserve it again if you still want it.',
        link: 'library:${r.bookId}',
      );
    }
    if (available(r.bookId) > 0) _holdForNext(r.bookId);
  }

  void _holdForNext(String bookId) {
    final next = queueFor(bookId).where((r) => !r.ready).firstOrNull;
    if (next == null) return;
    commit(
      () => _reservations = replaceWhere(
        _reservations,
        (r) => r.id == next.id,
        (r) => r.markReady(),
      ),
    );
    inbox.notify(
      [next.personId],
      kind: AlertKind.library,
      title: '${book(bookId).title} is ready',
      body: 'Pick it up from the library desk.',
      link: 'library:$bookId',
      about: next.id,
    );
  }

  @override
  String get key => 'library';

  @override
  Json toJson() => {
    'books': [for (final b in _books.values) b.toJson()],
    'loans': [for (final l in _loans) l.toJson()],
    'reservations': [for (final r in _reservations) r.toJson()],
  };

  @override
  void restore(Json json) => commit(() {
    _books = {for (final b in json.list('books', Book.fromJson)) b.id: b};
    _loans = json.list('loans', Loan.fromJson);
    _reservations = json.list('reservations', Reservation.fromJson);
  });
}
