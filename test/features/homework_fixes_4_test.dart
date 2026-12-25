import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/app.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/homework/set_detail.dart';

import '../crawl/crawl.dart';
import '../support/harness.dart';

const _reader = Reader('a phone', Screens.phone);

Future<void> _open(WidgetTester tester, String link) async {
  final context = tester
      .state<NavigatorState>(find.byType(Navigator).last)
      .context;
  context.openLink(link);
  await settle(tester, 1200);
}

Homework _set(School school, DateTime dueOn) => school.homework.assign(
  classId: '8B',
  subjectId: 'science',
  teacherId: Cast.okafor,
  title: 'Why the sky is blue',
  brief: 'Explain it to someone in Grade 5.',
  dueOn: dueOn,
);

void main() {
  setUpAll(loadAppFonts);

  group('homework on the page of a class', () {
    testWidgets('leads to who has not handed it in', (tester) async {
      final school = await openApp(tester, Role.teacher, _reader);
      final homework = _set(school, DateTime(2026, 3, 19, 9, 5));
      for (final s in school.directory.studentsIn('8B').take(2)) {
        school.homework
          ..submit(homework.id, s.id, text: 'Because of the air.')
          ..returnWork(homework.id, s.id, score: 10);
      }
      await _open(tester, 'classes:8B');
      final row = find.text(homework.title);
      await Scrollable.ensureVisible(tester.element(row), alignment: .5);
      await tester.pump();
      expect(find.text('2 of 20 handed in'), findsOneWidget);
      await tester.tap(row);
      await settle(tester, 1200);
      expect(find.byType(SetDetail), findsOneWidget);
      expect(find.text('Not handed in'), findsOneWidget);
      expect(find.text('Remind 18 students'), findsOneWidget);
    });

    testWidgets('is only overdue while someone still has to hand it in', (
      tester,
    ) async {
      final school = await openApp(tester, Role.teacher, _reader);
      final homework = _set(school, DateTime(2026, 3, 16, 9, 5));
      final [last, ...others] = school.directory.studentsIn('8B');
      for (final s in others) {
        school.homework.submit(homework.id, s.id, text: 'Because of the air.');
      }
      await _open(tester, 'classes:8B');
      expect(find.text('Overdue'), findsOneWidget);
      school.homework.submit(homework.id, last.id, text: 'The air.');
      await settle(tester, 600);
      expect(find.text(homework.title), findsOneWidget);
      expect(find.text('Overdue'), findsNothing);
    });

    testWidgets('is there for whoever has the lessons now', (tester) async {
      final school = await openApp(tester, Role.teacher, _reader);
      final homework = _set(school, DateTime(2026, 3, 19, 9, 5));
      school.directory.setActive(Cast.okafor, active: false);
      for (final l in school.timetable.lessonsLeftBehind) {
        school.timetable.setLesson(l.copyWith(teacherId: Cast.reyes));
      }
      school.session.signInAs(Cast.reyes);
      await settle(tester, 1500);
      await _open(tester, 'classes:8B');
      expect(find.text(homework.title), findsOneWidget);
    });
  });

  group('a page left open keeps up with the time:', () {
    /// Opens a page at two o'clock on Tuesday, and lets time pass.
    Future<void> watch(
      WidgetTester tester, {
      required String who,
      required String Function(Homework homework) link,
      required String at,
      required Duration pass,
      required String then,
      int due = 14 * 60 + 30,
      bool handedIn = false,
      bool marked = false,
    }) async {
      useScreen(tester, _reader.size);
      final (school, wait) = tickingSchool(DateTime(2026, 3, 17, 14));
      final homework = _set(school, DateTime(2026, 3, 17, 0, due));
      if (handedIn) {
        school.homework.submit(homework.id, Cast.maya, text: 'The air.');
      }
      if (marked) school.homework.returnWork(homework.id, Cast.maya, score: 9);
      school.session
        ..signInAs(who)
        ..learnSun();
      await tester.pumpWidget(SundialApp(school: school));
      await settle(tester, 1200);
      await _open(tester, link(homework));
      expect(find.textContaining(at), findsWidgets);
      expect(find.textContaining(then), findsNothing);
      wait(pass);
      school.clock.wake();
      await settle(tester, 600);
      expect(find.textContaining(then), findsWidgets);
      expect(find.textContaining(at), findsNothing);
    }

    const soon = Duration(minutes: 31);
    const nextDay = Duration(days: 1);

    testWidgets('what a teacher has set', (tester) async {
      await watch(
        tester,
        who: Cast.okafor,
        link: (_) => 'homework',
        at: ', due today, 2:30',
        pass: soon,
        then: 'was due today, 2:30',
      );
    });

    testWidgets('one homework, for its teacher', (tester) async {
      await watch(
        tester,
        who: Cast.okafor,
        link: (h) => 'homework:${h.id}',
        at: 'Due today, 2:30',
        pass: soon,
        then: 'Was due today, 2:30',
      );
    });

    testWidgets('a marked page, for its teacher', (tester) async {
      await watch(
        tester,
        who: Cast.okafor,
        link: (h) => 'marking:${h.id}/${Cast.maya}',
        handedIn: true,
        marked: true,
        at: 'Due today',
        pass: nextDay,
        then: 'Was due yesterday',
      );
    });

    testWidgets('the homework of a class', (tester) async {
      await watch(
        tester,
        who: Cast.okafor,
        link: (_) => 'classes:8B',
        at: '2:30',
        pass: soon,
        then: 'Overdue',
      );
    });

    testWidgets('what a student has to do', (tester) async {
      await watch(
        tester,
        who: Cast.maya,
        link: (_) => 'homework',
        at: 'Due today, 2:30',
        pass: nextDay,
        then: 'Was due yesterday',
      );
    });

    testWidgets('work that was handed in late', (tester) async {
      await watch(
        tester,
        who: Cast.maya,
        link: (h) => 'homework:${h.id}',
        due: 9 * 60,
        handedIn: true,
        at: 'Today, 2:00',
        pass: nextDay,
        then: 'Yesterday, 2:00',
      );
    });

    testWidgets('a day that was picked and has come', (tester) async {
      useScreen(tester, _reader.size);
      final (school, wait) = tickingSchool();
      school.session
        ..signInAs(Cast.okafor)
        ..learnSun();
      await tester.pumpWidget(SundialApp(school: school));
      await settle(tester, 1200);
      await _open(tester, 'homework:new-8B');
      await tester.enterText(find.byType(TextField).first, 'Why it is blue');
      await tester.enterText(find.byType(TextField).last, 'Explain it.');
      tester
          .widget<DateField>(find.byType(DateField))
          .onChanged(DateTime(2026, 3, 18));
      await settle(tester, 300);
      expect(find.text('Tomorrow'), findsWidgets);
      wait(const Duration(days: 2));
      school.clock.wake();
      await settle(tester, 300);
      final shown = tester.widget<DateField>(find.byType(DateField)).value!;
      expect(shown.isAfter(school.clock.now), isTrue);
      await tester.tap(find.text('Set for 8B'));
      await settle(tester, 900);
      expect(school.homework.forTeacher(Cast.okafor).first.dueOn, shown);
    });
  });
}
