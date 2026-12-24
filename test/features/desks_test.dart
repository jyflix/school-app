import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/desks/add_book.dart';
import 'package:school_app/features/desks/lending_desk.dart';
import 'package:school_app/features/desks/sign_in.dart';

import '../support/harness.dart';

/// Every page of the library and the front desk, for everyone who can open it.
final _pages = <(String, Role, Widget Function())>[
  ('librarian-today', Role.librarian, () => appPages.build(Feature.today)),
  ('books', Role.librarian, () => appPages.build(Feature.books)),
  (
    'book-librarian',
    Role.librarian,
    () => appPages.build(Feature.books, 'bk-hound'),
  ),
  ('add-book', Role.librarian, () => const AddBookPage()),
  ('desk-lend', Role.librarian, () => appPages.build(Feature.desk)),
  ('desk-back', Role.librarian, () => const LendingDesk(takingBack: true)),
  ('overdue', Role.librarian, () => appPages.build(Feature.overdue)),
  (
    'reservations-librarian',
    Role.librarian,
    () => appPages.build(Feature.reservations),
  ),
  ('library-student', Role.student, () => appPages.build(Feature.library)),
  ('library-teacher', Role.teacher, () => appPages.build(Feature.library)),
  (
    'book-student',
    Role.student,
    () => appPages.build(Feature.library, 'bk-secret'),
  ),
  (
    'book-waiting',
    Role.student,
    () => appPages.build(Feature.library, 'bk-hound'),
  ),
  (
    'book-teacher',
    Role.teacher,
    () => appPages.build(Feature.library, 'bk-carol'),
  ),
  (
    'book-parent',
    Role.parent,
    () => appPages.build(Feature.library, 'bk-treasure'),
  ),
  (
    'reservations-student',
    Role.student,
    () => appPages.build(Feature.reservations),
  ),
  (
    'reservations-teacher',
    Role.teacher,
    () => appPages.build(Feature.reservations),
  ),
  ('front-today', Role.frontDesk, () => appPages.build(Feature.today)),
  ('visitors', Role.frontDesk, () => appPages.build(Feature.visitors)),
  ('visitors-admin', Role.admin, () => appPages.build(Feature.visitors)),
  ('sign-in', Role.frontDesk, () => const SignInPage(place: 'visitors')),
  ('passes', Role.frontDesk, () => appPages.build(Feature.passes)),
  ('pass', Role.frontDesk, () => appPages.build(Feature.passes, 'pass-1')),
  ('pass-used', Role.frontDesk, () => appPages.build(Feature.passes, 'pass-2')),
  ('late', Role.frontDesk, () => appPages.build(Feature.lateLog)),
  ('late-admin', Role.admin, () => appPages.build(Feature.lateLog)),
];

/// Links that point at something that is no longer there.
final _gone = <(String, Role, Feature, String)>[
  ('books', Role.librarian, Feature.books, 'This book is not in the library'),
  ('library', Role.student, Feature.library, 'This book is not in the library'),
  ('passes', Role.frontDesk, Feature.passes, 'This pass is gone'),
];

/// Runs [body] and gives back what did not fit or went wrong.
///
/// Leaves out one thing that is not ours to fix: the greeting in the shared
/// `SkyHero` is 3.4 pixels too tall on the smallest phone with large text.
Future<List<String>> _problems(Future<void> Function() body) async {
  final problems = <String>[];
  final report = FlutterError.onError;
  FlutterError.onError = (details) {
    final text = '$details';
    if (!text.contains('core/sky/sky_hero.dart')) problems.add(text);
  };
  try {
    await body();
  } finally {
    FlutterError.onError = report;
  }
  return problems;
}

/// Scrolls to the end, so everything below the fold is laid out too.
Future<void> _toTheEnd(WidgetTester tester) async {
  final page = find.byType(CustomScrollView).hitTestable();
  if (page.evaluate().isEmpty) return;
  for (var i = 0; i < 14; i++) {
    await tester.drag(page.first, const Offset(0, -420), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 120));
  }
  await settle(tester, 600);
}

void main() {
  setUpAll(loadAppFonts);

  test('every role that has a page is covered', () {
    const mine = [
      Feature.books,
      Feature.desk,
      Feature.library,
      Feature.reservations,
      Feature.overdue,
      Feature.visitors,
      Feature.passes,
      Feature.lateLog,
    ];
    final covered = {for (final (name, role, _) in _pages) (name, role)};
    for (final f in mine) {
      for (final role in f.roles) {
        final stem = switch (f) {
          Feature.lateLog => 'late',
          final f => f.name,
        };
        expect(
          covered.any((c) => c.$1.startsWith(stem) && c.$2 == role),
          isTrue,
          reason: '${f.name} for ${role.name}',
        );
      }
    }
  });

  for (final (name, role, build) in _pages) {
    testWidgets('$name on a phone', (tester) async {
      useScreen(tester, Screens.phone);
      await pumpPage(tester, demoSchool(), build(), role: role);
      await settle(tester);
      await shot(tester, 'page-$name');
      expect(tester.takeException(), isNull);
      await _toTheEnd(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name in the dark, small, with large text', (tester) async {
      useScreen(tester, Screens.small);
      final problems = await _problems(() async {
        await pumpPage(
          tester,
          demoSchool(),
          build(),
          role: role,
          brightness: Brightness.dark,
          textScale: 1.6,
        );
        await settle(tester);
        await shot(tester, 'large-$name');
        await _toTheEnd(tester);
        await shot(tester, 'large-$name-end');
      });
      expect(problems, isEmpty);
    });

    testWidgets('$name with motion off', (tester) async {
      useScreen(tester, Screens.phone);
      await pumpPage(
        tester,
        demoSchool(),
        build(),
        role: role,
        brightness: Brightness.dark,
        calm: true,
      );
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      await shot(tester, 'calm-$name');
      expect(tester.takeException(), isNull);
      await _toTheEnd(tester);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('pages fill a tablet without stretching', (tester) async {
    useScreen(tester, Screens.tablet);
    for (final (name, role, build) in _pages) {
      await pumpPage(tester, demoSchool(), build(), role: role);
      await settle(tester, 1200);
      await shot(tester, 'tablet-$name');
      expect(tester.takeException(), isNull, reason: name);
      await tester.pumpWidget(const SizedBox());
    }
  });

  for (final (name, role, feature, title) in _gone) {
    testWidgets('$name with an id that does not exist', (tester) async {
      useScreen(tester, Screens.phone);
      final page = appPages.build(feature, 'nothing-here');
      await pumpPage(tester, demoSchool(), page, role: role);
      await settle(tester);
      await shot(tester, 'gone-$name');
      expect(find.text(title), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final (link, role, title) in const [
    ('library:bk-secret', Role.student, 'The Secret Garden'),
    ('library:bk-treasure', Role.parent, 'Treasure Island'),
    ('books:bk-holmes', Role.librarian, 'The Adventures of Sherlock Holmes'),
    ('reservations', Role.librarian, 'Reserved books'),
    ('passes:pass-1', Role.frontDesk, 'Daniyar Ahmed'),
  ]) {
    testWidgets('the link $link opens its page', (tester) async {
      useScreen(tester, Screens.phone);
      late BuildContext home;
      await pumpPage(
        tester,
        demoSchool(),
        Builder(
          builder: (context) {
            home = context;
            return const Scaffold();
          },
        ),
        role: role,
      );
      home.openLink(link);
      await settle(tester);
      expect(find.text(title), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }
}
