import 'dart:math' as math;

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
       _reservations = [...reservations] {
    directory.addListener(_followReaders);
  }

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

  /// Everything the library has, by title.
  List<Book> get books =>
      _books.values.where((b) => b.copies > 0).toList()
        ..sort((a, b) => a.title.compareTo(b.title));

  /// A book that somebody has or had, whether or not the library still has it.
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

  /// Copies that are out, or kept at the desk for someone.
  int inUse(String bookId) =>
      _loans.where((l) => l.bookId == bookId && l.isOut).length +
      _reservations.where((r) => r.bookId == bookId && r.ready).length;

  /// Copies on the shelf that nobody has a claim on.
  int available(String bookId) =>
      math.max(0, book(bookId).copies - inUse(bookId));

  /// Most borrowed first.
  List<({Book book, int times})> popular({int take = 5}) {
    final counts = <String, int>{};
    for (final l in _loans) {
      counts[l.bookId] = (counts[l.bookId] ?? 0) + 1;
    }
    final all = [
      for (final e in counts.entries)
        if (book(e.key).copies > 0) (book: book(e.key), times: e.value),
    ]..sort((a, b) => b.times.compareTo(a.times));
    return all.take(take).toList();
  }

  /// Puts a new book on the shelf, under an id of its own.
  Book addBook(Book draft) {
    final b = draft.copyWith(id: newId('book'));
    commit(() => _books = {..._books, b.id: b});
    return b;
  }

  /// Corrects what is written down about a book. There are never fewer copies
  /// than are [inUse], and new ones go to whoever is waiting. Returns the
  /// reservations that got one, for [undoChange].
  List<String> changeBook(Book changed) {
    final b = changed.copyWith(
      copies: math.max(changed.copies, inUse(changed.id)),
    );
    commit(() => _books = {..._books, b.id: b});
    return [for (var n = available(b.id); n > 0; n--) ?_holdForNext(b.id)];
  }

  /// Puts a book back as it was. Whoever [got] a copy that is not there after
  /// all is in line again, unless they have collected it.
  void undoChange(Book before, List<String> got) {
    _reservations
        .where((r) => r.ready && got.contains(r.id))
        .forEach((r) => _backInLine(r, 'It was marked as ready by mistake.'));
    changeBook(before);
  }

  /// Takes a book off the shelves for good, once every copy is back. Whoever
  /// had reserved it is told.
  void removeBook(String id) {
    if (_loans.any((l) => l.bookId == id && l.isOut)) return;
    final b = book(id);
    final queue = queueFor(id);
    commit(() {
      _books = {..._books, id: b.copyWith(copies: 0)};
      _reservations = _reservations.where((r) => r.bookId != id).toList();
    });
    for (final r in queue) {
      _forget(r.id);
    }
    inbox.notify(
      [for (final r in queue) r.personId],
      kind: AlertKind.library,
      title: '${b.title} is no longer in the library',
      body: 'Your reservation is gone with it.',
      link: 'library:$id',
    );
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

  /// The dates stamped in the copy at hand, oldest first: the times the book has
  /// been out and come back. Another copy that is still out has its own slip.
  List<DateTime> stampsOf(String bookId, {String? except}) => [
    for (final l in historyOf(bookId).reversed)
      if (!l.isOut && l.id != except) l.dueOn,
  ];

  int fineFor(Loan loan) => loan.daysLate(now) * finePerDay;

  /// Why someone cannot borrow a book right now, or null when they can.
  String? blockedReason(String bookId, String personId) {
    if (_readerBlock(bookId, personId) case final block?) return block;
    final held = _reservations.any(
      (r) => r.bookId == bookId && r.personId == personId && r.ready,
    );
    if (!held && available(bookId) == 0) return 'No copies on the shelf';
    return null;
  }

  /// The same, but only for what has to do with the reader.
  String? _readerBlock(String bookId, String personId) {
    final out = loansOf(personId).where((l) => l.isOut).toList();
    if (out.any((l) => l.bookId == bookId)) return 'Already has this book';
    if (out.length >= maxLoans) return 'Has $maxLoans books out already';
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
    if (reserved != null) _forget(reserved.id);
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
    _holdForNext(l.bookId, fromLoan: loanId);
    return loan(loanId);
  }

  /// Whether a book taken back can still go back out to who had it. Not once
  /// its copy has gone to someone else, or to someone who reserved it since.
  bool canUndoReturn(Loan before) =>
      loan(before.id)?.isOut == false &&
      (available(before.bookId) > 0 || _keptFrom(before) != null) &&
      _readerBlock(before.bookId, before.personId) == null;

  /// The reservation that a loan's copy is kept for since it came back.
  Reservation? _keptFrom(Loan loan) =>
      _reservations.where((r) => r.fromLoan == loan.id).firstOrNull;

  /// Puts a loan back as it was, after the wrong book was taken back. Whoever
  /// its copy was kept for is in line again.
  void undoReturn(Loan before) {
    if (!canUndoReturn(before)) return;
    final kept = available(before.bookId) > 0 ? null : _keptFrom(before);
    commit(
      () => _loans = replaceWhere(
        _loans,
        (l) => l.id == before.id,
        (_) => before,
      ),
    );
    if (kept != null) _backInLine(kept, 'It was marked as back by mistake.');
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
  bool remindedToday(Loan loan) =>
      inbox.toldAbout(loan.personId, loan.id).any((a) => sameDay(a.at, now));

  // Reservations -------------------------------------------------------------

  bool _here(String personId) => directory.find(personId)?.active ?? false;

  /// Everyone who reserved a book. Someone who has left is not in line, but has
  /// their place again if they come back.
  List<Reservation> get reservations =>
      _reservations.where((r) => _here(r.personId)).toList()
        ..sort((a, b) => a.at.compareTo(b.at));

  /// Passes on what was kept for someone who has left, and keeps a copy for
  /// someone who is back if there is one.
  void _followReaders() {
    for (final r in _reservations.where((r) => r.ready).toList()) {
      if (_here(r.personId)) continue;
      _backInLine(r, 'It was passed on while you were away.');
      _holdForNext(r.bookId, fromLoan: r.fromLoan);
    }
    for (final r in reservations.where((r) => !r.ready)) {
      if (available(r.bookId) > 0) _holdForNext(r.bookId);
    }
    // Whoever is only waiting comes and goes from the line without any of that.
    notifyListeners();
  }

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
    _forget(id);
    if (by != r.personId) {
      inbox.notify(
        [r.personId],
        kind: AlertKind.library,
        title: '${book(r.bookId).title} is no longer kept for you',
        body: 'Reserve it again if you still want it.',
        link: 'library:${r.bookId}',
      );
    }
    if (available(r.bookId) > 0) {
      _holdForNext(r.bookId, fromLoan: r.fromLoan);
    }
  }

  /// Takes back what was said about a reservation that is over.
  void _forget(String reservationId) => inbox
    ..withdraw(reservationId)
    ..withdraw('$reservationId/ready');

  /// Puts someone back in line, because the copy they had is not there. They
  /// hear [why] if they had read that it was ready.
  void _backInLine(Reservation held, String why) {
    commit(
      () => _reservations = replaceWhere(
        _reservations,
        (r) => r.id == held.id,
        (r) => r.markWaiting(),
      ),
    );
    final about = '${held.id}/ready';
    inbox.notify(
      inbox.withdraw(about),
      kind: AlertKind.library,
      title: '${book(held.bookId).title} is not ready yet',
      body: '$why You will hear when a copy is in.',
      link: 'library:${held.bookId}',
      about: about,
    );
  }

  /// Keeps a free copy for whoever waits longest, and returns their
  /// reservation. [fromLoan] may have brought it back.
  String? _holdForNext(String bookId, {String? fromLoan}) {
    final next = queueFor(bookId).where((r) => !r.ready).firstOrNull;
    if (next == null) return null;
    commit(
      () => _reservations = replaceWhere(
        _reservations,
        (r) => r.id == next.id,
        (r) => r.markReady(fromLoan: fromLoan),
      ),
    );
    final about = '${next.id}/ready';
    inbox.withdraw(about);
    inbox.notify(
      [next.personId],
      kind: AlertKind.library,
      title: '${book(bookId).title} is ready',
      body: 'Pick it up from the library desk.',
      link: 'library:$bookId',
      about: about,
    );
    return next.id;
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
