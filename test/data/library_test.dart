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
