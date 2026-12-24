import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/teaching/register_list.dart';
import 'package:school_app/features/teaching/register_room.dart';

import '../support/harness.dart';

/// Every page in this area, with each role that can open it.
const _pages = <(Role, Feature, String?)>[
  (Role.teacher, Feature.today, null),
  (Role.teacher, Feature.classes, null),
  (Role.teacher, Feature.classes, '8B'),
  (Role.teacher, Feature.classes, '7A'),
  (Role.teacher, Feature.register, null),
  (Role.teacher, Feature.register, '7B'),
  (Role.teacher, Feature.gradebook, null),
  (Role.teacher, Feature.gradebook, 'ex-mid-8B-science'),
  (Role.teacher, Feature.gradebook, 'ex-final-8B-science'),
  (Role.teacher, Feature.merits, null),
  (Role.teacher, Feature.merits, Cast.maya),
  (Role.admin, Feature.merits, null),
  (Role.admin, Feature.merits, Cast.maya),
  (Role.teacher, Feature.studentProfile, Cast.maya),
  (Role.admin, Feature.studentProfile, 'stu-080'),
  (Role.accountant, Feature.studentProfile, Cast.maya),
  (Role.librarian, Feature.studentProfile, Cast.leo),
  (Role.driver, Feature.studentProfile, 'stu-145'),
  (Role.frontDesk, Feature.studentProfile, 'stu-010'),
];

String _name((Role, Feature, String?) page) =>
    '${page.$1.name} ${page.$2.name}${page.$3 == null ? '' : ':${page.$3}'}';

void main() {
  setUpAll(loadAppFonts);

  group('opens on a phone:', () {
    for (final page in _pages) {
      testWidgets(_name(page), (tester) async {
        useScreen(tester, Screens.phone);
        final (role, feature, arg) = page;
        await pumpPage(
          tester,
          demoSchool(),
          appPages.build(feature, arg),
          role: role,
        );
        await settle(tester);
        await shot(
          tester,
          'page-${_name(page).replaceAll(RegExp('[ :]'), '-')}',
        );
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('small screen, large text, dark, then calm:', () {
    for (final page in _pages) {
      testWidgets(_name(page), (tester) async {
        useScreen(tester, Screens.small);
        final (role, feature, arg) = page;
        for (final calm in [false, true]) {
          await pumpPage(
            tester,
            demoSchool(),
            KeyedSubtree(
              key: ValueKey(calm),
              child: appPages.build(feature, arg),
            ),
            role: role,
            brightness: Brightness.dark,
            textScale: 1.6,
            calm: calm,
          );
          await settle(tester, calm ? 300 : 2200);
          if (!calm) {
            await shot(
              tester,
              'small-${_name(page).replaceAll(RegExp('[ :]'), '-')}',
            );
          }
          expect(tester.takeException(), isNull);
        }
      });
    }
  });

  group('fits a tablet:', () {
    for (final page in _pages.where((x) => x.$1 == Role.teacher)) {
      testWidgets(_name(page), (tester) async {
        useScreen(tester, Screens.tablet);
        await pumpPage(
          tester,
          demoSchool(),
          appPages.build(page.$2, page.$3),
          role: page.$1,
        );
        await settle(tester);
        await shot(
          tester,
          'tablet-${_name(page).replaceAll(RegExp('[ :]'), '-')}',
        );
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('a link to something that is not there:', () {
    for (final (role, feature, arg, says) in [
      (Role.teacher, Feature.classes, '99Z', 'That class is not here'),
      (Role.teacher, Feature.register, '99Z', 'That class is not here'),
      (Role.teacher, Feature.gradebook, 'nope', 'Not one of your papers'),
      // A real paper, but another teacher's.
      (
        Role.teacher,
        Feature.gradebook,
        'ex-mid-8B-maths',
        'Not one of your papers',
      ),
      (Role.teacher, Feature.merits, 'nope', 'That student is not here'),
      (Role.admin, Feature.studentProfile, 'nope', 'That student is not here'),
      // A real person, but not a student.
      (
        Role.admin,
        Feature.studentProfile,
        Cast.okafor,
        'That student is not here',
      ),
      (Role.admin, Feature.studentProfile, null, 'No student chosen'),
      (
        Role.parent,
        Feature.studentProfile,
        Cast.maya,
        'This page is for staff',
      ),
    ]) {
      testWidgets('${feature.name}:$arg', (tester) async {
        useScreen(tester, Screens.phone);
        await pumpPage(
          tester,
          demoSchool(),
          appPages.build(feature, arg),
          role: role,
        );
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(find.text(says), findsOneWidget);
      });
    }

    testWidgets('leads back to something useful', (tester) async {
      useScreen(tester, Screens.phone);
      await pumpPage(
        tester,
        demoSchool(),
        appPages.build(Feature.gradebook, 'nope'),
        role: Role.teacher,
      );
      await settle(tester);
      await tester.tap(find.text('Show my papers'));
      await settle(tester);
      expect(find.text('Unit test 2'), findsOneWidget);
    });
  });

  testWidgets('large text turns the seats into a list by itself', (
    tester,
  ) async {
    useScreen(tester, Screens.phone);
    for (final (scale, room) in [(1.0, true), (1.6, false)]) {
      await pumpPage(
        tester,
        demoSchool(),
        KeyedSubtree(
          key: ValueKey(scale),
          child: appPages.build(Feature.register, '8B'),
        ),
        role: Role.teacher,
        textScale: scale,
      );
      await settle(tester);
      expect(find.byType(RegisterRoom), room ? findsOneWidget : findsNothing);
      expect(find.byType(RegisterList), room ? findsNothing : findsOneWidget);
    }
  });

  group('Today', () {
    testWidgets('leads with the register, and lets it go once taken', (
      tester,
    ) async {
      useScreen(tester, const Size(390, 1500));
      final s = demoSchool();
      await pumpPage(
        tester,
        s,
        appPages.build(Feature.today),
        role: Role.teacher,
      );
      await settle(tester);
      expect(find.text('8B has no register'), findsOneWidget);
      expect(find.text('2 requests for time off'), findsOneWidget);
      expect(find.text('3 questions to answer'), findsOneWidget);
      s.attendance.take(
        classId: '8B',
        date: tuesday,
        by: Cast.okafor,
        marks: s.attendance.suggested('8B', tuesday),
      );
      await settle(tester, 400);
      expect(find.text('8B has no register'), findsNothing);
    });

    testWidgets('opens the register and the class', (tester) async {
      useScreen(tester, const Size(390, 1500));
      await pumpPage(
        tester,
        demoSchool(),
        appPages.build(Feature.today),
        role: Role.teacher,
      );
      await settle(tester);
      await tester.tap(find.text('Take the register'));
      await settle(tester);
      expect(find.byType(RegisterRoom), findsOneWidget);
      await tester.tap(roundButton('Back'));
      await settle(tester, 900);
      await tester.tap(find.text('Lab 2, Grade 7A'));
      await settle(tester);
      expect(find.text('Set homework'), findsOneWidget);
      expect(find.text('Search 20 students'), findsOneWidget);
    });

    testWidgets('has something to say on a day without lessons', (
      tester,
    ) async {
      useScreen(tester, const Size(390, 1500));
      // A Saturday.
      final s = demoSchool(DateTime(2026, 3, 21, 11));
      await pumpPage(
        tester,
        s,
        appPages.build(Feature.today),
        role: Role.teacher,
      );
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('No lessons today'), findsOneWidget);
      expect(find.textContaining('has no register'), findsNothing);
    });

    testWidgets('shows a lesson someone is covering', (tester) async {
      useScreen(tester, const Size(390, 1700));
      final s = demoSchool();
      final cover = s.timetable.covers.firstWhere(
        (c) =>
            c.coverTeacherId != null &&
            TimetableStore.periodForSlot(c.slot).start > s.clock.minuteOfDay,
      );
      s.session.signInAs(cover.coverTeacherId!);
      await pumpPage(tester, s, appPages.build(Feature.today));
      await settle(tester);
      expect(find.textContaining('Covering ${cover.classId}'), findsOneWidget);
    });
  });
}
