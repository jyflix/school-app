import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/desks/add_book.dart';
import 'package:school_app/features/desks/book_page.dart';
import 'package:school_app/features/desks/desk_words.dart';
import 'package:school_app/features/desks/lending_desk.dart';
import 'package:school_app/features/desks/slip.dart';

import '../support/harness.dart';

/// Signs in as [role] and shows [page].
Future<void> _as(
  WidgetTester tester,
  School school,
  Role role,
  Widget page, {
  Size size = Screens.phone,
}) async {
  useScreen(tester, size);
  school.session.signInAs(Cast.demoFor[role]!);
  await tester.pumpWidget(const SizedBox());
  await pumpPage(tester, school, page, role: role);
  await settle(tester);
}

Future<void> _tap(WidgetTester tester, Finder finder, [int ms = 1600]) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await settle(tester, ms);
}

Future<void> _type(WidgetTester tester, String hint, String text) async {
  await tester.enterText(find.widgetWithText(SearchField, hint), text);
  await settle(tester, 1600);
}

/// The button inside the row that shows [title].
Finder _inRow(String title, String button) => find.descendant(
  of: find.ancestor(of: find.text(title), matching: find.byType(RowTile)),
  matching: find.text(button),
);

/// A book with every copy out and nobody waiting for it.
Book _allOut(School s) => s.library.books.firstWhere(
  (b) =>
      s.library.available(b.id) == 0 &&
      s.library.reservations.every((r) => r.bookId != b.id),
);

AppButton _button(WidgetTester tester, String label) =>
    tester.widget(find.widgetWithText(AppButton, label));

void main() {
  setUpAll(loadAppFonts);

  group('lending', () {
    testWidgets('the stamp fits the slip on the smallest phone', (
      tester,
    ) async {
      await _as(
        tester,
        demoSchool(),
        Role.librarian,
        appPages.build(Feature.reservations),
        size: Screens.small,
      );
      await _tap(tester, find.text('Hand over').first);
      await _tap(tester, find.text('Lend until 31 Mar'), 2200);
      expect(tester.takeException(), isNull);
      final slip = tester.getRect(find.byType(DueSlip));
      final stamp = tester.getRect(find.byType(Stamp));
      expect(slip.top <= stamp.top && stamp.bottom <= slip.bottom, isTrue);
    });

    testWidgets('stamps the due date onto the slip', (tester) async {
      final s = demoSchool();
      await _as(tester, s, Role.librarian, appPages.build(Feature.desk));
      await _type(tester, 'Name or card number', 'maya');
      await _tap(tester, find.text('Maya Fernandes'));
      await _type(tester, 'Title or author', 'sherlock');
      await _tap(tester, find.text('The Adventures of Sherlock Holmes'));
      expect(find.byType(Stamp), findsNothing);

      await tester.tap(find.text('Lend until 31 Mar'));
      await settle(tester);
      expect(find.widgetWithText(Stamp, '31 MAR'), findsOneWidget);
      expect(find.text('Maya has it until Tuesday 31 March.'), findsOneWidget);
      final loan = s.library
          .loansOf(Cast.maya)
          .singleWhere((l) => l.bookId == 'bk-holmes' && l.isOut);
      expect(loan.dueOn, DateTime(2026, 3, 31));
      expect(s.library.issuedOn(tuesday), 1);

      // The desk is clear again for whoever is next.
      await _tap(tester, find.text('Next reader'));
      expect(find.text('Who is borrowing?'), findsOneWidget);
      expect(find.text('Which book?'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('finds a borrower by the number on their card', (tester) async {
      final s = demoSchool();
      await _as(tester, s, Role.librarian, appPages.build(Feature.desk));
      final number = cardNumber(Cast.leo);
      await _type(tester, 'Name or card number', number.substring(0, 5));
      await _tap(tester, find.text('Leo Fernandes'));
      expect(find.text('Which book for Leo?'), findsOneWidget);
      expect(find.textContaining('card $number'), findsOneWidget);

      // It has to be the number people can read on the card itself.
      await _as(tester, s, Role.student, appPages.build(Feature.idCard));
      await _tap(tester, find.text('Show the code'));
      final bars = tester
          .widgetList<CodeView>(find.byType(CodeView))
          .map((c) => c.data);
      expect(bars, contains(cardNumber(Cast.maya)));
    });

    testWidgets('refuses someone at their limit, and says why', (tester) async {
      final s = demoSchool();
      s.library
        ..issue('bk-holmes', Cast.maya)
        ..issue('bk-anne', Cast.maya);
      expect(
        s.library.loansOf(Cast.maya).where((l) => l.isOut),
        hasLength(LibraryStore.maxLoans),
      );
      await _as(tester, s, Role.librarian, appPages.build(Feature.desk));
      await _type(tester, 'Name or card number', 'maya');
      await _tap(tester, find.text('Maya Fernandes'));
      await _type(tester, 'Title or author', 'princess');
      await _tap(tester, find.text('A Little Princess'));
      expect(
        find.textContaining('Maya has 4 books out already.'),
        findsOneWidget,
      );
      expect(_button(tester, 'Lend until 31 Mar').onPressed, isNull);
      await shot(tester, 'desk-refused');

      // One tap to the way out of it: her own books, ready to take back.
      await _tap(tester, find.text('Take one back first'));
      expect(find.text('Take back'), findsNWidgets(LibraryStore.maxLoans + 1));
      await _tap(tester, _inRow('Anne of Green Gables', 'Take back'));
      expect(s.library.blockedReason('bk-princess', Cast.maya), isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('offers the queue when every copy is out', (tester) async {
      final s = demoSchool();
      await _as(
        tester,
        s,
        Role.librarian,
        const LendingDesk(bookId: 'bk-hound'),
      );
      await _type(tester, 'Name or card number', 'leo f');
      await _tap(tester, find.text('Leo Fernandes'));
      expect(
        find.textContaining('No copies on the shelf. 2 people waiting'),
        findsOneWidget,
      );
      await _tap(tester, find.text('Reserve it for Leo'));
      expect(s.library.reservationOf('bk-hound', Cast.leo)?.ready, isFalse);
      expect(
        find.textContaining('Leo is already in the queue for it.'),
        findsOneWidget,
      );
    });
  });

  group('taking back', () {
    testWidgets('an overdue book, with its fine', (tester) async {
      final s = demoSchool();
      final loan = s.library.overdue.first;
      await _as(tester, s, Role.librarian, const LendingDesk(takingBack: true));
      final title = s.library.book(loan.bookId).title;
      await _tap(tester, _inRow(title, 'Take back'));
      expect(find.text('12 days late'), findsWidgets);
      expect(find.text(r'$3'), findsOneWidget);
      await shot(tester, 'take-back-late');
      await _tap(tester, find.text('Fine paid, take it back'));
      expect(find.widgetWithText(Stamp, 'BACK'), findsOneWidget);
      expect(find.textContaining('Put it back on shelf'), findsOneWidget);
      await shot(tester, 'take-back-done');
      final back = s.library.loan(loan.id)!;
      expect(back.isOut, isFalse);
      expect(back.fine, 12 * LibraryStore.finePerDay);
      expect(s.library.overdue, hasLength(4));
      expect(tester.takeException(), isNull);
    });

    testWidgets('says who to keep it for', (tester) async {
      final s = demoSchool();
      await _as(tester, s, Role.librarian, const LendingDesk(takingBack: true));
      await _type(tester, 'Book, name or card number', 'hound');
      await _tap(tester, _inRow('The Hound of the Baskervilles', 'Take back'));
      expect(
        find.textContaining('Keep it for Maya Fernandes, Grade 8B.'),
        findsOneWidget,
      );
      await _tap(tester, find.text('Take it back'));
      expect(
        find.textContaining('Keep it at the desk for Maya Fernandes'),
        findsOneWidget,
      );
      expect(s.library.reservationOf('bk-hound', Cast.maya)!.ready, isTrue);
    });

    testWidgets('on time takes one tap, and can be undone', (tester) async {
      final s = demoSchool();
      final loan = s.library
          .loansOf(Cast.maya)
          .firstWhere((l) => l.bookId == 'bk-secret');
      await _as(tester, s, Role.librarian, const LendingDesk(takingBack: true));
      await _tap(tester, _inRow('The Secret Garden', 'Take back'));
      expect(s.library.loan(loan.id)!.isOut, isFalse);
      expect(find.text('Back on shelf C2'), findsOneWidget);
      await _tap(tester, find.text('Undo'));
      expect(s.library.loan(loan.id)!.isOut, isTrue);
      expect(s.library.loan(loan.id)!.dueOn, loan.dueOn);
    });
  });

  group('reading', () {
    testWidgets('renews twice, then is told why not', (tester) async {
      final (s, wait) = tickingSchool();
      await _as(tester, s, Role.student, appPages.build(Feature.library));
      Loan loan() => s.library
          .loansOf(Cast.maya)
          .firstWhere((l) => l.bookId == 'bk-secret');
      expect(find.text('Due tomorrow'), findsOneWidget);
      for (var i = 1; i <= LibraryStore.maxRenewals; i++) {
        final button = find.descendant(
          of: find.byKey(ValueKey(loan().id)),
          matching: find.text('Renew'),
        );
        await _tap(tester, button);
        expect(loan().renewals, i);
        expect(button, findsNothing);
        wait(const Duration(days: 1));
        s.clock.wake();
        await settle(tester, 600);
      }
      expect(loan().dueOn, DateTime(2026, 4));
      expect(find.text('Renewed 2 times already'), findsOneWidget);
      await shot(tester, 'library-renewed');
      expect(s.library.renew(loan().id), isNotNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('reserves, waits, and collects', (tester) async {
      final s = demoSchool();
      final book = _allOut(s);
      final loan = s.library.openLoans.firstWhere((l) => l.bookId == book.id);

      await _as(
        tester,
        s,
        Role.student,
        appPages.build(Feature.library, book.id),
      );
      await _tap(tester, find.text('Reserve'));
      expect(find.text('You are 1st in line'), findsOneWidget);
      expect(s.library.reservationOf(book.id, Cast.maya)!.ready, isFalse);

      // A copy comes back, and is kept for her.
      s.library.returnBook(loan.id);
      await _as(tester, s, Role.student, appPages.build(Feature.reservations));
      expect(find.text('Collect it from the library desk.'), findsOneWidget);
      await shot(tester, 'reservations-ready');

      await _as(
        tester,
        s,
        Role.librarian,
        appPages.build(Feature.reservations),
      );
      await _tap(tester, _inRow(book.title, 'Hand over'));
      await _tap(tester, find.text('Lend until 31 Mar'), 2200);
      expect(find.widgetWithText(Stamp, '31 MAR'), findsOneWidget);
      await shot(tester, 'hand-over');
      expect(s.library.reservationOf(book.id, Cast.maya), isNull);
      expect(
        s.library.loansOf(Cast.maya).where((l) => l.isOut).map((l) => l.bookId),
        contains(book.id),
      );
      await _tap(tester, find.text('Done'));
      expect(find.text(book.title), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('leaves the queue only after a check', (tester) async {
      final s = demoSchool();
      await _as(tester, s, Role.student, appPages.build(Feature.reservations));
      final leave = roundButton(
        'Leave the queue for The Hound of the Baskervilles',
      );
      await _tap(tester, leave);
      await _tap(tester, find.text('Stay in line'));
      expect(s.library.reservationOf('bk-hound', Cast.maya), isNotNull);
      await _tap(tester, leave);
      await _tap(tester, find.text('Leave the queue').last);
      expect(s.library.reservationOf('bk-hound', Cast.maya), isNull);
      expect(find.text('Nothing reserved'), findsOneWidget);
    });

    testWidgets('remembers what they have read before', (tester) async {
      final s = demoSchool();
      await _as(tester, s, Role.student, appPages.build(Feature.library));
      await _tap(tester, find.text('Read before').first);
      expect(find.text('The Time Machine'), findsWidgets);
      await shot(tester, 'library-card');
      await _tap(tester, find.text('The Time Machine').last);
      expect(find.byType(BookPage), findsOneWidget);
    });

    testWidgets('sees every state a book can be in', (tester) async {
      final s = demoSchool();
      for (final (id, words) in [
        ('bk-secret', 'Due tomorrow'),
        ('bk-hound', 'You are 1st in line'),
        (_allOut(s).id, 'Every copy is out'),
        ('bk-carol', 'On the shelf'),
      ]) {
        await _as(tester, s, Role.student, appPages.build(Feature.library, id));
        expect(find.text(words), findsOneWidget, reason: id);
      }
      // Reserving a book that is in keeps a copy at the desk straight away.
      await _tap(tester, find.text('Reserve'));
      expect(find.text('Ready to collect'), findsOneWidget);
      expect(s.library.reservationOf('bk-carol', Cast.maya)!.ready, isTrue);
    });
  });

  group('the catalogue', () {
    testWidgets('narrows down by search and by kind', (tester) async {
      final s = demoSchool();
      await _as(tester, s, Role.librarian, appPages.build(Feature.books));
      Finder spine(String title) => find.bySemanticsLabel(RegExp('^$title'));
      expect(spine('The Moonstone'), findsWidgets);
      await _type(tester, 'Search title or author', 'dickens');
      expect(spine('A Christmas Carol'), findsWidgets);
      expect(spine('The Moonstone'), findsNothing);
      await _type(tester, 'Search title or author', 'zzz');
      expect(find.text('No book matches that'), findsOneWidget);
      await _type(tester, 'Search title or author', '');
      await _tap(tester, find.text('Poetry'));
      expect(spine('Gitanjali'), findsWidgets);
      expect(spine('The Moonstone'), findsNothing);
    });

    testWidgets('can be a plain list', (tester) async {
      final s = demoSchool();
      await _as(tester, s, Role.librarian, appPages.build(Feature.books));
      await _tap(tester, roundButton('Show a list'));
      expect(find.text('Jack London, shelf A1'), findsWidgets);
      await shot(tester, 'books-list');
      await _tap(tester, find.text('The Call of the Wild'));
      expect(find.byType(BookPage), findsOneWidget);
    });

    testWidgets('gets a new book, once the form is right', (tester) async {
      final s = demoSchool();
      final before = s.library.books.length;
      await _as(tester, s, Role.librarian, appPages.build(Feature.books));
      await _tap(tester, find.text('Add a book'));
      await _tap(tester, find.text('Put it on the shelf'));
      expect(find.text('Type the title'), findsOneWidget);
      expect(find.text('Type a year'), findsOneWidget);
      expect(s.library.books, hasLength(before));

      Future<void> fill(String label, String text) async {
        final field = find.widgetWithText(AppField, label);
        await tester.ensureVisible(field);
        await tester.enterText(field, text);
        await tester.pump();
      }

      await fill('Title', 'The Railway Children');
      await fill('Author', 'Edith Nesbit');
      await _tap(tester, find.text('Classics'));
      await fill('Year', '1906');
      await fill('Pages', '242');
      await shot(tester, 'add-book-filled');
      await _tap(tester, find.text('Put it on the shelf'), 2600);
      expect(find.byType(AddBookPage), findsNothing);
      final book = s.library.books.singleWhere(
        (b) => b.title == 'The Railway Children',
      );
      expect(book.genre, Genre.classic);
      expect(book.copies, 1);
      expect(book.shelf, startsWith('C'));
      expect(
        find.bySemanticsLabel(RegExp('^The Railway Children')),
        findsWidgets,
      );
      await shot(tester, 'books-added');
      expect(tester.takeException(), isNull);
    });
  });

  group('overdue books', () {
    testWidgets('everyone can be reminded at once', (tester) async {
      final s = demoSchool();
      await _as(tester, s, Role.librarian, appPages.build(Feature.overdue));
      final before = s.inbox.forPerson(Cast.anita).length;
      await _tap(tester, find.text('Remind 5 people'));
      expect(find.text('Reminded today'), findsWidgets);
      expect(find.byType(AppButton).hitTestable(), findsNothing);
      expect(s.inbox.forPerson(Cast.leo).first.title, 'Library book overdue');
      // Leo's parent hears about it too.
      expect(s.inbox.forPerson(Cast.anita), hasLength(before + 1));
      await shot(tester, 'overdue-reminded');
    });

    testWidgets('open up to call, chat or take back', (tester) async {
      final dialled = <String>[];
      const phone = MethodChannel('plugins.flutter.io/url_launcher');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(phone, (call) async {
        if (call.method == 'launch') {
          dialled.add((call.arguments as Map)['url'] as String);
        }
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(phone, null));
      final s = demoSchool();
      await _as(
        tester,
        s,
        Role.librarian,
        appPages.build(Feature.overdue),
        size: const Size(390, 1100),
      );
      await _tap(tester, find.text('Treasure Island'));
      await shot(tester, 'overdue-open');
      expect(find.textContaining('Anita'), findsWidgets);
      await _tap(tester, find.text('Call').hitTestable());
      expect(dialled.single, startsWith('tel:'));
      await _tap(tester, find.text('Take back').hitTestable());
      await _tap(tester, find.text('Fine paid, take it back'));
      expect(s.library.overdue, hasLength(4));
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('the librarian sees what crossed the desk today', (tester) async {
    final s = demoSchool();
    s.library
      ..issue('bk-holmes', Cast.leo)
      ..returnBook(s.library.loansOf(Cast.maya).firstWhere((l) => l.isOut).id);
    await _as(
      tester,
      s,
      Role.librarian,
      appPages.build(Feature.today),
      size: const Size(390, 1900),
    );
    expect(find.text('1 lent, 1 taken back.'), findsOneWidget);
    expect(find.textContaining('Lent to Leo Fernandes'), findsOneWidget);
    expect(find.textContaining('Back from Maya Fernandes'), findsOneWidget);
    await shot(tester, 'librarian-today-busy');
  });
}
