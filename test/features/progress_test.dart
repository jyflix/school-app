import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/progress/progress.dart';

import '../support/harness.dart';

/// Scrolls a page to its end, so everything on it has been laid out.
Future<void> readThrough(WidgetTester tester) async {
  final scroll = tester.state<ScrollableState>(
    find
        .descendant(
          of: find.byType(CustomScrollView),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  final position = scroll.position;
  while (position.pixels < position.maxScrollExtent) {
    position.jumpTo(math.min(position.pixels + 260, position.maxScrollExtent));
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  setUpAll(loadAppFonts);

  group('every page, for everyone who can open it', () {
    for (final feature in progressPages.keys) {
      for (final role in feature.roles) {
        final name = '${feature.name}, ${role.name}';

        testWidgets(name, (tester) async {
          useScreen(tester, Screens.phone);
          await pumpPage(
            tester,
            demoSchool(),
            appPages.build(feature),
            role: role,
          );
          await settle(tester);
          await readThrough(tester);
          expect(tester.takeException(), isNull);
        });

        testWidgets('$name, small screen, large text, dark', (tester) async {
          useScreen(tester, Screens.small);
          await pumpPage(
            tester,
            demoSchool(),
            appPages.build(feature),
            role: role,
            brightness: Brightness.dark,
            textScale: 1.6,
          );
          await settle(tester);
          await readThrough(tester);
          expect(tester.takeException(), isNull);
        });

        testWidgets('$name, motion off', (tester) async {
          useScreen(tester, Screens.phone);
          await pumpPage(
            tester,
            demoSchool(),
            appPages.build(feature),
            role: role,
            calm: true,
          );
          await settle(tester, 400);
          await readThrough(tester);
          // Long enough for the scrollbar to fade.
          await settle(tester, 1200);
          expect(tester.takeException(), isNull);
          // Nothing is left moving once the page is there.
          expect(tester.binding.transientCallbackCount, 0);
        });
      }
    }
  });

  testWidgets('every page fits a tablet', (tester) async {
    useScreen(tester, Screens.tablet);
    for (final feature in progressPages.keys) {
      await pumpPage(
        tester,
        demoSchool(),
        appPages.build(feature),
        role: feature.roles.contains(Role.admin) ? Role.admin : Role.student,
      );
      await settle(tester, 1200);
      await readThrough(tester);
      expect(tester.takeException(), isNull, reason: feature.name);
      await tester.pumpWidget(const SizedBox());
    }
  });

  group('links', () {
    Future<School> open(
      WidgetTester tester,
      Feature feature,
      String arg,
      Role role,
    ) async {
      useScreen(tester, Screens.phone);
      final school = demoSchool();
      await pumpPage(tester, school, appPages.build(feature, arg), role: role);
      await settle(tester);
      expect(tester.takeException(), isNull);
      return school;
    }

    testWidgets('a report card opens on the exam it names', (tester) async {
      await open(tester, Feature.reportCard, 'ex-unit1', Role.student);
      expect(find.textContaining('Unit test 1, '), findsOneWidget);
      expect(find.text('81%'), findsOneWidget);
    });

    testWidgets('a report that is not out yet says so', (tester) async {
      await open(tester, Feature.reportCard, 'ex-unit2', Role.student);
      expect(find.text('Unit test 2 is not out yet'), findsOneWidget);
      expect(find.text('Share as PDF'), findsNothing);
      await tester.tap(find.text('See the latest report'));
      await settle(tester);
      expect(find.text('Share as PDF'), findsOneWidget);
      expect(find.text('85%'), findsOneWidget);
    });

    testWidgets('a report for an exam that does not exist', (tester) async {
      await open(tester, Feature.reportCard, 'gone', Role.parent);
      expect(find.text('Report not found'), findsOneWidget);
    });

    testWidgets('attendance switches a parent to the child it names', (
      tester,
    ) async {
      final school = await open(
        tester,
        Feature.attendance,
        Cast.leo,
        Role.parent,
      );
      expect(school.session.focusStudent.id, Cast.leo);
      // And the parent can still switch back.
      await tester.tap(find.text('Maya'));
      await settle(tester);
      expect(school.session.focusStudent.id, Cast.maya);
      expect(find.text('Student not found'), findsNothing);
    });

    testWidgets('staff can open any student, and see who it is', (
      tester,
    ) async {
      await open(tester, Feature.attendance, Cast.leo, Role.admin);
      expect(find.textContaining('Leo Fernandes'), findsOneWidget);
      expect(find.text('Report an absence'), findsNothing);
    });

    testWidgets('badges open for the child they name', (tester) async {
      final school = await open(
        tester,
        Feature.achievements,
        Cast.leo,
        Role.parent,
      );
      expect(school.session.focusStudent.id, Cast.leo);
      final badges = school.recognition.badgesFor(Cast.leo);
      final earned = badges.where((b) => b.earned).length;
      expect(find.text('$earned of ${badges.length} earned'), findsOneWidget);
    });

    testWidgets('nobody sees a student who is not theirs', (tester) async {
      for (final feature in [Feature.attendance, Feature.achievements]) {
        await open(tester, feature, Cast.leo, Role.student);
        expect(find.text('Student not found'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());

        final other = demoSchool().directory.students.firstWhere(
          (s) => s.id != Cast.maya && s.id != Cast.leo,
        );
        await open(tester, feature, other.id, Role.parent);
        expect(find.text('Student not found'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());

        await open(tester, feature, 'nobody', Role.parent);
        expect(find.text('Student not found'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      }
      await open(tester, Feature.attendance, 'nobody', Role.teacher);
      expect(find.text('Student not found'), findsOneWidget);
    });
  });
}
