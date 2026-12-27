import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/app.dart';
import 'package:school_app/app/lessons.dart';
import 'package:school_app/app/today_frame.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/account/student_today.dart';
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

  for (final role in Role.values) {
    testWidgets('a screen reader begins with who you are, ${role.name}', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      useScreen(tester, Screens.phone);
      final school = demoSchool()..session.signInAs(Cast.demoFor[role]!);
      await tester.pumpWidget(SundialApp(school: school));
      await settle(tester, 1500);
      final first = tester.semantics.simulatedAccessibilityTraversal().first;
      expect(
        first.getSemanticsData().label,
        'Good morning, ${school.session.me.firstName}\nTuesday 17 March',
      );
      expect(first, isSemantics(namesRoute: true));
      handle.dispose();
    });
  }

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
}
