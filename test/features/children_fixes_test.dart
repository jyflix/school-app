import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/child_switch.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';

/// What concerns a parent of more than one child.
void main() {
  setUpAll(loadAppFonts);

  /// Follows the newest news of Maya's and Leo's mother that says [words], as a
  /// tap on it does.
  Future<void> openNews(
    WidgetTester tester,
    School school, [
    String words = '',
  ]) async {
    final news = school.inbox
        .forPerson(Cast.anita)
        .firstWhere((a) => a.title.contains(words));
    await pumpPage(
      tester,
      school,
      Builder(
        builder: (context) => Center(
          child: AppButton(
            'Open',
            onPressed: () => context.openLink(news.link!),
          ),
        ),
      ),
      role: Role.parent,
    );
    expect(school.session.focusStudent.id, Cast.maya);
    await tester.tap(find.text('Open'));
    await settle(tester);
  }

  group('news about one child opens on that child, whoever is picked', () {
    testWidgets('who changed class', (tester) async {
      useScreen(tester, Screens.phone);
      final s = demoSchool();
      s.directory.moveToClass(Cast.leo, '6A');
      await openNews(tester, s);
      expect(find.text('Class teacher of 6A'), findsOneWidget);
      expect(s.session.focusStudent.id, Cast.leo);
      // From there on it is whoever is picked.
      await tester.tap(find.text('Maya'));
      await settle(tester, 800);
      expect(find.text('Class teacher of 8B'), findsOneWidget);
    });

    testWidgets('whose mark changed', (tester) async {
      useScreen(tester, const Size(390, 1800));
      final s = demoSchool();
      final exam = s.exams.published.last;
      final line = s.exams.report(Cast.leo, exam.id).first;
      s.exams.setMark(line.paper.id, Cast.leo, line.score - 5);
      await openNews(tester, s);
      expect(find.text('Leo Fernandes'), findsOneWidget);
      expect(find.text('Maya Fernandes'), findsNothing);
      expect(s.session.focusStudent.id, Cast.leo);
    });

    testWidgets('who got on the bus that both of them take', (tester) async {
      useScreen(tester, Screens.phone);
      final s = demoSchool(DateTime(2026, 3, 17, 14, 45));
      s.transport
        ..start('north', TripRun.afternoon)
        ..tickOn(s.transport.trip('north', TripRun.afternoon), Cast.leo);
      await openNews(tester, s);
      expect(find.textContaining('Leo got on at'), findsOneWidget);
      expect(s.session.focusStudent.id, Cast.leo);
    });

    testWidgets('whose timetable changed', (tester) async {
      useScreen(tester, Screens.phone);
      final s = demoSchool();
      final lesson = s.timetable.weekly(classId: '5A', weekday: 1).first;
      s.timetable.setLesson(lesson.copyWith(room: 'Library'));
      await openNews(tester, s);
      expect(s.session.focusStudent.id, Cast.leo);
    });
  });

  testWidgets('news about a child who has left does not show another one', (
    tester,
  ) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool();
    s.directory
      ..moveToClass(Cast.leo, '6A')
      ..setActive(Cast.leo, active: false);
    await openNews(tester, s, 'Leo is in 6A now');
    expect(find.text('Student not found'), findsOneWidget);
    expect(find.text('Maya Fernandes'), findsNothing);
  });

  for (final feature in [Feature.child, Feature.exams]) {
    testWidgets('a report card opened from ${feature.name} is no longer news', (
      tester,
    ) async {
      useScreen(tester, const Size(390, 1800));
      final s = demoSchool();
      final exam = s.exams.published.last;
      final line = s.exams.report(Cast.leo, exam.id).first;
      s.inbox.notify(
        [Cast.anita],
        kind: AlertKind.grade,
        title: '${exam.name} results are out',
        body: 'For every child.',
        link: 'reportCard:${exam.id}',
      );
      s.exams.setMark(line.paper.id, Cast.leo, line.score - 5);
      Iterable<String> unread() => [
        for (final a in s.inbox.forPerson(Cast.anita))
          if (!a.read && a.link!.startsWith('reportCard:')) a.title,
      ];
      expect(unread(), hasLength(2));

      await pumpPage(tester, s, appPages.build(feature), role: Role.parent);
      s.session.pickChild(Cast.leo);
      await settle(tester);
      await tester.tap(find.text(exam.name).first);
      await settle(tester);
      expect(find.text('Leo Fernandes'), findsOneWidget);
      expect(unread(), isEmpty);
    });
  }

  group('picking the other child', () {
    double left(WidgetTester tester, String words) =>
        tester.getTopLeft(find.text(words).first).dx;

    for (final (feature, words) in [
      (Feature.fees, 'Left to pay'),
      (Feature.attendance, 'of days in school'),
      (Feature.exams, 'Final exams'),
      (Feature.canteen, 'In the lunch wallet'),
      (Feature.clubs, 'Mondays'),
      (Feature.child, 'Recent merits'),
      (Feature.health, 'Sick bay visits'),
      (Feature.bus, 'The way home'),
      (Feature.timetable, 'Swipe for the next day. Pinch to see the week.'),
      (Feature.syllabus, 'Taught'),
    ]) {
      testWidgets('slides ${feature.name} over in their direction', (
        tester,
      ) async {
        useScreen(tester, const Size(390, 1800));
        await pumpPage(
          tester,
          demoSchool(),
          appPages.build(feature),
          role: Role.parent,
        );
        await settle(tester);
        final rest = left(tester, words);
        final header = tester.getTopLeft(find.byType(ChildSwitch));

        // Leo comes after Maya, so his page comes in from the right.
        await tester.tap(find.text('Leo').first);
        await tester.pump();
        expect(left(tester, words), greaterThan(rest));
        expect(tester.getTopLeft(find.byType(ChildSwitch)), header);
        await settle(tester, 400);
        expect(left(tester, words), rest);

        await tester.tap(find.text('Maya').first);
        await tester.pump();
        expect(left(tester, words), lessThan(rest));
        await settle(tester, 400);
        expect(left(tester, words), rest);
      });
    }

    testWidgets('changes the page at once when motion is off', (tester) async {
      useScreen(tester, Screens.phone);
      await pumpPage(
        tester,
        demoSchool(),
        appPages.build(Feature.fees),
        role: Role.parent,
        calm: true,
      );
      await settle(tester);
      final rest = left(tester, 'Left to pay');
      await tester.tap(find.text('Leo').first);
      await tester.pump();
      expect(left(tester, 'Left to pay'), rest);
      expect(find.text(r'$1,200 is due Tue 24 Mar.'), findsOneWidget);
    });

    testWidgets('leaves the page still when it is over', (tester) async {
      useScreen(tester, Screens.phone);
      await pumpPage(
        tester,
        demoSchool(),
        appPages.build(Feature.fees),
        role: Role.parent,
      );
      await settle(tester, 1500);
      await tester.tap(find.text('Leo').first);
      await settle(tester, 1500);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });
}
