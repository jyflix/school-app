import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/desks/book_look.dart';
import 'package:school_app/features/desks/desk_words.dart';
import 'package:school_app/features/desks/loan_path.dart';
import 'package:school_app/features/desks/shelf.dart';

import '../support/harness.dart';

double _contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}

void main() {
  setUpAll(loadAppFonts);

  group('LibraryStore', () {
    late LibraryStore library;
    late School school;

    setUp(() {
      school = demoSchool();
      library = school.library;
    });

    test('activityOn has what went out and what came back', () {
      expect(library.activityOn(tuesday), isEmpty);
      final back = library.loansOf(Cast.maya).firstWhere((l) => l.isOut);
      final out = library.issue('bk-holmes', Cast.leo)!;
      library.returnBook(back.id);
      expect(library.activityOn(tuesday).map((l) => l.id).toSet(), {
        out.id,
        back.id,
      });
      expect(library.activityOn(addDays(tuesday, 1)), isEmpty);
    });

    test('historyOf has every loan of one book, latest first', () {
      final loan = library.issue('bk-time', Cast.leo)!;
      final all = library.historyOf('bk-time');
      expect(all.first.id, loan.id);
      expect(all.length, greaterThan(1));
      expect(all.every((l) => l.bookId == 'bk-time'), isTrue);
      for (final (i, l) in all.skip(1).indexed) {
        expect(l.issuedOn.isAfter(all[i].issuedOn), isFalse);
      }
    });

    test('stampsOf has the times a book was out and came back', () {
      final before = library.stampsOf('bk-holmes');
      expect(
        before.length,
        library.historyOf('bk-holmes').where((l) => !l.isOut).length,
      );
      expect(before, [...before]..sort());
      final loan = library.issue('bk-holmes', Cast.leo)!;
      expect(library.stampsOf('bk-holmes'), before);
      library.returnBook(loan.id);
      expect(library.stampsOf('bk-holmes'), [...before, loan.dueOn]);
      expect(library.stampsOf('bk-holmes', except: loan.id), before);
    });

    test('undoReturn puts a loan back as it was', () {
      final late = library.overdue.first;
      final fine = library.fineFor(late);
      library.returnBook(late.id);
      expect(library.overdue.any((l) => l.id == late.id), isFalse);
      library.undoReturn(late);
      final again = library.loan(late.id)!;
      expect(again.isOut, isTrue);
      expect(again.dueOn, late.dueOn);
      expect(library.fineFor(again), fine);
      expect(library.returnedOn(tuesday), 0);
    });

    test('renewBlock says why before anyone tries', () {
      final (school, wait) = tickingSchool();
      final library = school.library;
      Loan loan(String book, String person) => library
          .loansOf(person)
          .firstWhere((l) => l.bookId == book && l.isOut);
      final secret = loan('bk-secret', Cast.maya);
      expect(library.renewBlock(secret.id), isNull);
      expect(library.renew(secret.id), isNull);
      expect(library.renewBlock(secret.id), 'You can renew it from tomorrow');
      wait(const Duration(days: 1));
      expect(library.renew(secret.id), isNull);
      expect(library.renewBlock(secret.id), 'Renewed 2 times already');
      expect(library.renew(secret.id), 'Renewed 2 times already');

      final hound = library.openLoans.firstWhere((l) => l.bookId == 'bk-hound');
      expect(library.renewBlock(hound.id), 'Someone else is waiting for it');
      library.returnBook(hound.id);
      expect(library.renewBlock(hound.id), 'This book is already back');
    });

    test('a copy given up goes to the next person waiting', () {
      final hound = library.openLoans.firstWhere((l) => l.bookId == 'bk-hound');
      final [first, second] = library.queueFor('bk-hound');
      expect(first.personId, Cast.maya);

      // Nothing to give while the only copy is out.
      library.cancelReservation(first.id, by: first.personId);
      expect(
        library.reservationOf('bk-hound', second.personId)!.ready,
        isFalse,
      );

      library.reserve('bk-hound', Cast.maya);
      library.returnBook(hound.id);
      final kept = library.reservationOf('bk-hound', second.personId)!;
      expect(kept.ready, isTrue);
      library.cancelReservation(kept.id, by: kept.personId);
      expect(library.reservationOf('bk-hound', Cast.maya)!.ready, isTrue);
      expect(library.available('bk-hound'), 0);
      expect(
        school.inbox.forPerson(Cast.maya).first.title,
        'The Hound of the Baskervilles is ready',
      );
    });
  });

  group('FrontDeskStore', () {
    test('undoSignOut puts a visitor back with the same badge', () {
      final desk = demoSchool().frontDesk;
      final ola = desk.inside.firstWhere((v) => v.name == 'Ola Bergstrom');
      desk.signOut(ola.id);
      expect(desk.inside.any((v) => v.id == ola.id), isFalse);
      desk.undoSignOut(ola.id);
      final back = desk.inside.firstWhere((v) => v.id == ola.id);
      expect(back.badge, ola.badge);
      expect(back.arrivedAt, ola.arrivedAt);
      expect(back.leftAt, isNull);
    });

    test('undoSignOut does nothing once the badge is taken', () {
      final desk = demoSchool().frontDesk;
      final ola = desk.inside.firstWhere((v) => v.name == 'Ola Bergstrom');
      desk.signOut(ola.id);
      final next = desk.signIn(
        name: 'Nils Berg',
        phone: '303 555 0144',
        purpose: 'Repair',
        hostId: ola.hostId,
      );
      expect(next.badge, ola.badge);
      desk.undoSignOut(ola.id);
      expect(desk.inside.any((v) => v.id == ola.id), isFalse);
    });
  });

  group('books', () {
    test('lettering can be read on every cloth, day and night', () {
      for (final book in demoSchool().library.books) {
        for (final dark in [false, true]) {
          final look = BookLook.of(book, dark: dark);
          expect(
            _contrast(look.foil, look.cloth),
            greaterThanOrEqualTo(4.5),
            reason: '${book.title}, dark: $dark',
          );
        }
      }
    });

    test('spines are wide enough to tap and fit on their shelf', () {
      for (final book in demoSchool().library.books) {
        final look = BookLook.of(book, dark: false);
        expect(look.thickness, greaterThanOrEqualTo(44), reason: book.title);
        expect(look.spineHeight, lessThanOrEqualTo(BookLook.shelf));
      }
    });

    test('stand by shelf mark, then by title', () {
      final books = inShelfOrder(demoSchool().library.books);
      for (var i = 1; i < books.length; i++) {
        final (a, b) = (books[i - 1], books[i]);
        final byShelf = a.shelf.compareTo(b.shelf);
        expect(byShelf, lessThanOrEqualTo(0));
        if (byShelf == 0) expect(a.title.compareTo(b.title), lessThan(0));
      }
    });
  });

  test('places in a queue read the way people say them', () {
    expect(
      [1, 2, 3, 4, 11, 12, 13, 21, 22, 111, 112].map(ordinal).toList(),
      '1st 2nd 3rd 4th 11th 12th 13th 21st 22nd 111th 112th'.split(' '),
    );
  });

  testWidgets('a loan path works for new, late and renewed loans', (
    tester,
  ) async {
    useScreen(tester, Screens.phone);
    final (s, wait) = tickingSchool();
    final renewed = s.library
        .loansOf(Cast.maya)
        .firstWhere((l) => l.bookId == 'bk-secret');
    s.library.renew(renewed.id);
    wait(const Duration(days: 1));
    s.library.renew(renewed.id);
    for (final loan in [
      s.library.issue('bk-holmes', Cast.leo)!,
      s.library.overdue.first,
      s.library.loan(renewed.id)!,
    ]) {
      await pumpPage(tester, s, Scaffold(body: LoanPath(loan)));
      await settle(tester, 1200);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
