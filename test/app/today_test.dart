import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/app.dart';
import 'package:school_app/app/lessons.dart';
import 'package:school_app/app/today_frame.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/account/student_today.dart';
import 'package:school_app/features/account/welcome.dart';
import 'package:school_app/features/teaching/teacher_today.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<BuildContext> page(WidgetTester tester, School school) async {
    useScreen(tester, Screens.phone);
    late BuildContext context;
    await pumpPage(
      tester,
      school,
      Builder(
        builder: (c) {
          context = c;
          return const SizedBox();
        },
      ),
    );
    return context;
  }

  testWidgets(
    'only the time it is now is "now", not where the sun is dragged',
    (tester) async {
      final context = await page(tester, demoSchool());
      for (final m in [
        // Assembly and break have gone by at 10:24, lunch is still to come.
        for (final minute in [8 * 60 + 5, 10 * 60, 12 * 60])
          bellMoment(context, minute),
        lessonMoment(context, const [], 13 * 60, free: 'Free period'),
      ]) {
        expect(m.live, isFalse, reason: m.title);
        expect(m.eyebrow, contains(' to '), reason: m.title);
        expect(m.badge, isNull, reason: m.title);
        expect(m.detail, isNot(contains('Until')), reason: m.title);
      }
    },
  );

  testWidgets('a break that is on now says how much of it is left', (
    tester,
  ) async {
    final lunch = TimetableStore.bells.firstWhere(
      (p) => p.kind == PeriodKind.lunch,
    );
    final at = DateTime(2026, 3, 17).add(Duration(minutes: lunch.start + 5));
    final context = await page(tester, demoSchool(at));
    final m = bellMoment(context, lunch.start + 5);
    expect(m.title, lunch.label);
    expect(m.eyebrow, 'Now');
    expect(m.live, isTrue);
    expect(m.badge, '${lunch.end - lunch.start - 5} min left');
  });

  testWidgets('a teacher has no free period at the weekend', (tester) async {
    useScreen(tester, Screens.phone);
    await pumpPage(
      tester,
      demoSchool(DateTime(2026, 3, 22, 11)),
      const TeacherToday(),
      role: Role.teacher,
    );
    await settle(tester);
    expect(find.text('Free period'), findsNothing);
    expect(find.text('No school today'), findsWidgets);
  });

  testWidgets('the greeting turns at noon by itself', (tester) async {
    final (school, wait) = tickingSchool(DateTime(2026, 3, 17, 11, 59));
    useScreen(tester, Screens.phone);
    await pumpPage(tester, school, const StudentToday());
    await settle(tester);
    expect(find.textContaining('Good morning'), findsOneWidget);
    wait(const Duration(minutes: 2));
    // What its timer does every few seconds.
    school.clock.wake();
    await settle(tester, 600);
    expect(find.textContaining('Good afternoon'), findsOneWidget);
  });

  testWidgets('on a tablet the sky starts where the page below it does', (
    tester,
  ) async {
    useScreen(tester, Screens.tablet, top: 24, bottom: 20);
    await pumpPage(tester, demoSchool(), const StudentToday());
    await settle(tester);
    final greeting = tester.getTopLeft(find.textContaining('Good morning')).dx;
    final below = tester.getTopLeft(find.byType(Section).first).dx;
    expect(greeting, below);
    expect(greeting, greaterThan(80));
  });

  testWidgets('the small bar of Today keeps the whole name of the lesson', (
    tester,
  ) async {
    useScreen(tester, Screens.small, top: 20, bottom: 0);
    await pumpPage(tester, demoSchool(), const StudentToday(), textScale: 1.6);
    await settle(tester);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -700));
    await settle(tester, 800);
    final titles = find.descendant(
      of: find.byType(SkyHero),
      matching: find.text('Science'),
    );
    expect(titles, findsWidgets);
    for (final e in titles.evaluate()) {
      final line = e.renderObject! as RenderBox;
      expect(
        line.getMaxIntrinsicWidth(double.infinity),
        lessThanOrEqualTo(line.size.width + .5),
      );
    }
  });

  for (final (size, text) in [
    (const Size(375, 667), 1.0),
    (const Size(360, 640), 1.0),
    (const Size(360, 720), 1.0),
    (const Size(390, 844), 1.0),
    (const Size(390, 844), 1.6),
    (const Size(360, 640), 1.3),
    (const Size(320, 568), 1.0),
    (const Size(320, 568), 1.6),
    (const Size(320, 568), 2.0),
    (const Size(430, 932), 2.0),
    (Screens.tablet, 1.0),
  ]) {
    testWidgets('the welcome page fits a ${size.width.round()} by '
        '${size.height.round()} phone at text size $text', (tester) async {
      useScreen(tester, size, top: size.height < 700 ? 20 : 47);
      tester.platformDispatcher.textScaleFactorTestValue = text;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final school = demoSchool();
      await tester.pumpWidget(SundialApp(school: school));
      await settle(tester, 4200);
      for (var i = 0; i < Role.values.length; i++) {
        final panel = find.descendant(
          of: find.byType(WelcomePage),
          matching: find.byType(SingleChildScrollView),
        );
        for (final e in panel.evaluate()) {
          final position =
              (find
                              .descendant(
                                of: find.byWidget(e.widget),
                                matching: find.byType(Scrollable),
                              )
                              .evaluate()
                              .first
                          as StatefulElement)
                      .state
                  as ScrollableState;
          expect(
            position.position.maxScrollExtent,
            0,
            reason: '${Role.values[i].label} is cut off',
          );
        }
        await shot(tester, 'welcome-${size.width.round()}-$text-$i');
        await tester.fling(
          find.byType(PageView),
          Offset(-size.width / 2, 0),
          900,
        );
        await settle(tester, 900);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
