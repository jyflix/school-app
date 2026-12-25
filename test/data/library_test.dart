import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/school.dart';

void main() {
  late School s;
  late LibraryStore library;
  setUp(() {
    s = demoSchool();
    library = s.library;
  });

  int out(String book) =>
      library.openLoans.where((l) => l.bookId == book).length;

  /// A loan of the only copy of a book that nobody is waiting for.
  Loan lone() => library.openLoans.firstWhere(
    (l) =>
        library.book(l.bookId).copies == 1 &&
        library.queueFor(l.bookId).isEmpty,
  );
  final reader = Cast.okafor;

  test('undoing an old return never lends more copies than there are', () {
    final before = lone();
    library.returnBook(before.id);
    expect(library.issue(before.bookId, reader), isNotNull);
    library.undoReturn(before);
    expect(out(before.bookId), 1);
    expect(library.loan(before.id)!.isOut, isFalse);
  });

  test('undoing a return leaves a copy that is now kept for someone', () {
    final before = lone();
    library.returnBook(before.id);
    library.reserve(before.bookId, reader);
    expect(library.reservationOf(before.bookId, reader)!.ready, isTrue);
    library.undoReturn(before);
    expect(out(before.bookId), 0);
  });

  test('undoing a return puts whoever it was kept for back in line', () {
    final before = lone();
    final title = library.book(before.bookId).title;
    library
      ..reserve(before.bookId, Cast.maya)
      ..returnBook(before.id);
    final r = library.reservationOf(before.bookId, Cast.maya)!;
    List<String> news() => [
      for (final a in s.inbox.forPerson(Cast.maya))
        if (a.about == '${r.id}/ready') a.title,
    ];
    expect(news(), ['$title is ready']);

    // Nobody had read it, so nobody needs to hear that it was wrong.
    library.undoReturn(before);
    expect(library.loan(before.id)!.isOut, isTrue);
    expect(library.reservationOf(before.bookId, Cast.maya)!.ready, isFalse);
    expect(library.available(before.bookId), 0);
    expect(news(), isEmpty);

    library.returnBook(before.id);
    s.inbox.markAllRead(Cast.maya);
    library
      ..undoReturn(before)
      ..undoReturn(before);
    expect(news(), ['$title is not ready yet']);

    library.returnBook(before.id);
    expect(news(), ['$title is ready']);
    // Collected, so there is nothing left to say or to undo.
    expect(library.issue(before.bookId, Cast.maya), isNotNull);
    expect(news(), isEmpty);
    expect(library.canUndoReturn(before), isFalse);
  });

  test('a copy passed on by the first in line still goes back out', () {
    final before = lone();
    library
      ..reserve(before.bookId, Cast.maya)
      ..reserve(before.bookId, reader)
      ..returnBook(before.id)
      ..cancelReservation(
        library.reservationOf(before.bookId, Cast.maya)!.id,
        by: Cast.maya,
      );
    expect(library.reservationOf(before.bookId, reader)!.ready, isTrue);
    library.undoReturn(before);
    expect(library.loan(before.id)!.isOut, isTrue);
    expect(library.reservationOf(before.bookId, reader)!.ready, isFalse);
  });

  group('a book', () {
    test('that gets more copies goes to those waiting for it', () {
      final loan = lone();
      library
        ..reserve(loan.bookId, Cast.maya)
        ..reserve(loan.bookId, reader);
      final book = library.book(loan.bookId);
      library.changeBook(book.copyWith(copies: 4));
      expect(library.queueFor(book.id).every((r) => r.ready), isTrue);
      expect(library.available(book.id), 1);
      expect(
        s.inbox.forPerson(Cast.maya).first.title,
        '${book.title} is ready',
      );

      // One is out and two are kept, so three it is.
      library.changeBook(book.copyWith(copies: 1));
      expect(library.book(book.id).copies, 3);
      expect(library.available(book.id), 0);
    });

    test('put back as it was, has no more copies than it had', () {
      final loan = lone();
      final before = library.book(loan.bookId);
      library
        ..reserve(before.id, Cast.maya)
        ..reserve(before.id, reader);
      List<String> news(String id) => [
        for (final a in s.inbox.forPerson(id))
          if (a.link == 'library:${before.id}') a.title,
      ];
      final got = library.changeBook(before.copyWith(copies: 4));
      expect(library.queueFor(before.id).every((r) => r.ready), isTrue);
      s.inbox.markAllRead(Cast.maya);
      library.undoChange(before, got);
      expect(library.book(before.id).copies, 1);
      expect(library.queueFor(before.id).any((r) => r.ready), isFalse);
      // Only one of them had read that it was ready.
      expect(news(Cast.maya), ['${before.title} is not ready yet']);
      expect(news(reader), isEmpty);
    });

    test('put back as it was, still counts a copy that was collected', () {
      final loan = lone();
      final before = library.book(loan.bookId);
      library.reserve(before.id, Cast.maya);
      final got = library.changeBook(before.copyWith(copies: 2));
      expect(library.issue(before.id, Cast.maya), isNotNull);
      library.undoChange(before, got);
      expect(library.book(before.id).copies, 2);
      expect(out(before.id), 2);
    });

    test('stays on the shelves until its last copy is back', () {
      final loan = lone();
      final book = library.book(loan.bookId);
      library
        ..reserve(book.id, Cast.maya)
        ..removeBook(book.id);
      expect(library.books, contains(book));

      library
        ..returnBook(loan.id)
        ..removeBook(book.id);
      expect(library.books.map((b) => b.id), isNot(contains(book.id)));
      expect(library.search(book.title), isEmpty);
      expect(library.queueFor(book.id), isEmpty);
      final news = [
        for (final a in s.inbox.forPerson(Cast.maya))
          if (a.link == 'library:${book.id}') a.title,
      ];
      expect(news.first, '${book.title} is no longer in the library');
      expect(news, isNot(contains('${book.title} is ready')));

      // Whoever had it still sees what it was.
      expect(library.book(book.id).title, book.title);
      expect(library.historyOf(book.id), isNotEmpty);
      expect(library.canUndoReturn(loan), isFalse);
      expect(
        library.popular(take: 1000).map((p) => p.book.id),
        isNot(contains(book.id)),
      );
    });
  });

  group('whoever leaves the school', () {
    late Loan loan;
    late String title;
    setUp(() {
      loan = lone();
      title = library.book(loan.bookId).title;
      library
        ..reserve(loan.bookId, Cast.maya)
        ..reserve(loan.bookId, reader);
    });

    void isHere(String id, {required bool here}) =>
        s.directory.setActive(id, active: here);
    List<(String, bool)> line() => [
      for (final r in library.queueFor(loan.bookId)) (r.personId, r.ready),
    ];
    List<String> news(String id) => [
      for (final a in s.inbox.forPerson(id))
        if (a.link == 'library:${loan.bookId}') a.title,
    ];

    test('is not in line for a book, until they are back', () {
      isHere(Cast.maya, here: false);
      expect(line(), [(reader, false)]);
      expect(
        library.reservations.map((r) => r.personId),
        isNot(contains(Cast.maya)),
      );
      library.returnBook(loan.id);
      expect(line(), [(reader, true)]);
      expect(news(Cast.maya), isEmpty);
      isHere(Cast.maya, here: true);
      expect(line(), [(Cast.maya, false), (reader, true)]);
    });

    test('does not keep anyone from renewing', () {
      isHere(Cast.maya, here: false);
      expect(library.renewBlock(loan.id), 'Someone else is waiting for it');
      isHere(reader, here: false);
      expect(
        library.renewBlock(loan.id),
        isNot('Someone else is waiting for it'),
      );
    });

    test('has a copy that was kept for them go to the next in line', () {
      library.returnBook(loan.id);
      expect(line(), [(Cast.maya, true), (reader, false)]);
      s.inbox.markAllRead(Cast.maya);
      isHere(Cast.maya, here: false);
      expect(line(), [(reader, true)]);
      expect(news(reader).first, '$title is ready');

      // Back again, she must not go on thinking that it is there for her.
      isHere(Cast.maya, here: true);
      expect(line(), [(Cast.maya, false), (reader, true)]);
      expect(news(Cast.maya).first, '$title is not ready yet');

      // The copy is still the one that came back, if that was a mistake.
      expect(library.canUndoReturn(loan), isTrue);
      library.undoReturn(loan);
      expect(line(), [(Cast.maya, false), (reader, false)]);
      expect(library.loan(loan.id)!.isOut, isTrue);
    });

    test('finds it kept for them on their return, if nobody took it', () {
      library
        ..cancelReservation(
          library.reservationOf(loan.bookId, reader)!.id,
          by: reader,
        )
        ..returnBook(loan.id);
      isHere(Cast.maya, here: false);
      expect(library.available(loan.bookId), 1);
      expect(news(Cast.maya), isEmpty);
      isHere(Cast.maya, here: true);
      expect(line(), [(Cast.maya, true)]);
      expect(library.available(loan.bookId), 0);
      expect(news(Cast.maya), ['$title is ready']);
    });
  });

  test('renewing twice in one day does not use up a renewal', () {
    final (school, wait) = tickingSchool();
    final loan = school.library
        .loansOf(Cast.maya)
        .firstWhere((l) => l.bookId == 'bk-secret');
    expect(school.library.renew(loan.id), isNull);
    expect(school.library.renew(loan.id), 'You can renew it from tomorrow');
    expect(school.library.loan(loan.id)!.renewals, 1);
    wait(const Duration(days: 1));
    expect(school.library.renew(loan.id), isNull);
    expect(school.library.loan(loan.id)!.renewals, 2);
  });

  test('a copy already kept for someone does not stop others renewing', () {
    final loan = library.openLoans.firstWhere(
      (l) =>
          library.available(l.bookId) > 0 &&
          library.queueFor(l.bookId).isEmpty &&
          library.renewBlock(l.id) == null,
    );
    library.reserve(loan.bookId, reader);
    expect(library.reservationOf(loan.bookId, reader)!.ready, isTrue);
    expect(library.renewBlock(loan.id), isNull);
  });

  group('an overdue reminder', () {
    test('counts one day as one, and tells parents whose book it is', () {
      final (school, wait) = tickingSchool();
      final loan = school.library
          .loansOf(Cast.leo)
          .firstWhere((l) => l.bookId == 'bk-treasure');
      expect(loan.daysLate(school.clock.now), 2);
      wait(const Duration(days: -1));
      school.library.remindOverdue([loan.id]);
      AppAlert last(String person) =>
          school.inbox.forPerson(person).firstWhere((a) => a.about == loan.id);
      expect(last(Cast.leo).body, 'Treasure Island, 1 day late.');
      expect(last(Cast.anita).title, "Leo's library book is overdue");
    });

    test('counts for the day also when the reader has cleared it', () {
      final loan = library.overdue.first;
      library.remindOverdue([loan.id]);
      s.inbox
        ..markAllRead(loan.personId)
        ..clearRead(loan.personId);
      expect(library.remindedToday(loan), isTrue);
    });

    test('goes away once the book is back', () {
      final loan = library.overdue.first;
      library.remindOverdue([loan.id]);
      expect(library.remindedToday(loan), isTrue);
      library.returnBook(loan.id);
      expect(library.remindedToday(loan), isFalse);
    });
  });

  test('a reader hears when the desk reserves for them, and the librarian does '
      'not', () {
    AppAlert first(String person) => s.inbox.forPerson(person).first;
    final before = first(Cast.duarte);
    final title = library.book(lone().bookId).title;
    library.reserve(lone().bookId, Cast.maya, by: Cast.duarte);
    expect(first(Cast.maya).title, '$title is reserved for you');
    expect(first(Cast.duarte), before);
  });

  test('a reader hears when the desk stops keeping a book for them', () {
    final before = lone();
    library
      ..reserve(before.bookId, Cast.maya)
      ..returnBook(before.id);
    final title = library.book(before.bookId).title;
    List<String> titles() => [
      for (final a in s.inbox.forPerson(Cast.maya)) a.title,
    ];
    expect(titles().first, '$title is ready');
    library.cancelReservation(
      library.reservationOf(before.bookId, Cast.maya)!.id,
      by: Cast.duarte,
    );
    expect(titles().first, '$title is no longer kept for you');
    expect(titles(), isNot(contains('$title is ready')));
  });
}
