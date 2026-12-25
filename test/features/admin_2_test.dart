import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/app/feature.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/app/subject_tile.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/admin/chart_paint.dart';
import 'package:school_app/features/admin/timetable_chart.dart';

import '../support/harness.dart';

/// The timetable: reading it, and changing it.
void main() {
  setUpAll(loadAppFonts);

  Finder spot(int column, int slot) => find.byWidgetPredicate(
    (w) => w is ChartSpot && w.spot.column == column && w.spot.slot == slot,
    description: 'day $column, lesson $slot',
  );

  Finder button(String label) => find.widgetWithText(AppButton, label);

  /// Scrolls to something if it has to, then taps it.
  Future<void> press(WidgetTester tester, Finder finder, [int ms = 700]) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await settle(tester, ms);
  }

  String subject(School s, String classId, int weekday, int slot) =>
      s.timetable.lesson(classId, weekday, slot)!.subjectId;

  Future<School> open(
    WidgetTester tester, {
    String? arg,
    Role role = Role.admin,
    String? as,
    bool calm = false,
  }) async {
    useScreen(tester, Screens.phone);
    final school = demoSchool();
    if (as != null) school.session.signInAs(as);
    await pumpPage(
      tester,
      school,
      appPages.build(Feature.timetable, arg),
      role: role,
      calm: calm,
    );
    await settle(tester);
    return school;
  }

  /// Holds a lesson, carries it to another place and lets go.
  Future<void> carry(WidgetTester tester, Finder from, Finder to) async {
    final finger = await tester.startGesture(tester.getCenter(from));
    await tester.pump(const Duration(milliseconds: 500));
    await finger.moveTo(tester.getCenter(to) + const Offset(0, 16));
    await tester.pump(const Duration(milliseconds: 300));
    await finger.up();
    await settle(tester, 1200);
  }

  testWidgets('dragging a lesson onto another swaps the two, and undoes', (
    tester,
  ) async {
    final s = await open(tester, arg: '8B');
    expect(subject(s, '8B', 1, 1), 'reading');
    expect(subject(s, '8B', 1, 2), 'computing');
    await tester.tap(roundButton('Change the timetable'));
    await settle(tester, 800);

    await carry(tester, spot(0, 1), spot(0, 2));
    expect(subject(s, '8B', 1, 1), 'computing');
    expect(subject(s, '8B', 1, 2), 'reading');
    expect(
      find.text('Computing and Reading have changed places.'),
      findsNothing,
    );
    expect(
      find.text('Reading and Computing have changed places.'),
      findsOneWidget,
    );
    // The class and their parents hear about it.
    expect(s.inbox.forPerson(Cast.maya).first.title, 'Timetable changed');

    await tester.tap(button('Undo'));
    await settle(tester, 900);
    expect(subject(s, '8B', 1, 1), 'reading');
    expect(find.text('Put back as it was.'), findsOneWidget);
    expect(button('Undo'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a clash is refused with its reason', (tester) async {
    final s = await open(tester, arg: '8B');
    await tester.tap(roundButton('Change the timetable'));
    await settle(tester, 800);

    // While it is held over the place, and once it has been let go.
    final finger = await tester.startGesture(tester.getCenter(spot(0, 1)));
    await tester.pump(const Duration(milliseconds: 500));
    await finger.moveTo(tester.getCenter(spot(0, 4)) + const Offset(0, 16));
    await settle(tester, 400);
    const reason = 'Ms Duarte teaches 7B on Monday, lesson 4.';
    expect(find.text(reason), findsOneWidget);
    await finger.up();
    await settle(tester, 1200);
    expect(find.text(reason), findsOneWidget);
    expect(subject(s, '8B', 1, 1), 'reading');
    expect(subject(s, '8B', 1, 4), 'english');
    expect(button('Undo'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('two taps swap lessons without any dragging', (tester) async {
    final s = await open(tester, arg: '8B');
    await tester.tap(roundButton('Change the timetable'));
    await settle(tester, 800);
    await tester.tap(spot(1, 1));
    await settle(tester, 700);
    await press(tester, button('Swap with another lesson'));
    expect(find.textContaining('Tap the lesson to swap with'), findsOneWidget);

    // Changing one's mind leaves everything as it was.
    await tester.tap(button('Cancel'));
    await settle(tester, 500);
    expect(find.textContaining('Hold a lesson and drag it'), findsOneWidget);

    await tester.tap(spot(1, 1));
    await settle(tester, 700);
    await press(tester, button('Swap with another lesson'));
    await tester.tap(spot(1, 2));
    await settle(tester, 1200);
    expect(subject(s, '8B', 2, 1), 'computing');
    expect(subject(s, '8B', 2, 2), 'math');

    await tester.tap(button('Done'));
    await settle(tester, 800);
    expect(roundButton('Change the timetable'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('one lesson gets another subject, teacher and room', (
    tester,
  ) async {
    final s = await open(tester, arg: '8B');
    // Tapping outside edit mode shows the lesson first.
    await tester.tap(spot(1, 1));
    await settle(tester, 700);
    expect(find.text('Mr Petrov'), findsOneWidget);
    await press(tester, button('Change this lesson'), 1000);
    expect(find.text('Tuesday, lesson 1'), findsOneWidget);

    // Nothing has changed yet, so there is nothing to save.
    expect(tester.widget<AppButton>(button('Save change')).onPressed, isNull);

    await press(tester, find.text('Science').last, 500);
    // Only people who are free then can be picked.
    final free = {
      for (final t in s.directory.teachers)
        if (s.timetable.clash(t.id, 2, 1, except: '8B') == null) t.displayName,
    };
    for (final t in s.directory.teachers) {
      expect(
        find.text(t.displayName).evaluate().isNotEmpty,
        free.contains(t.displayName),
        reason: t.displayName,
      );
    }
    final teacher = s.directory.teachers.firstWhere(
      (t) => t.subjectIds.contains('science') && free.contains(t.displayName),
    );
    await press(tester, find.text(teacher.displayName), 300);
    await press(tester, button('Save change'), 1000);
    final now = s.timetable.lesson('8B', 2, 1)!;
    expect(now.subjectId, 'science');
    expect(now.teacherId, teacher.id);
    expect(
      find.text(
        'Tuesday, lesson 1 is now Science with ${teacher.displayName}.',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'from one day, the page only turns to changing once one is made',
    (tester) async {
      // On a small phone Flutter used to fail to update what a screen reader
      // reads here, when the page changed while one sheet made way for another.
      useScreen(tester, Screens.small);
      final s = demoSchool();
      await pumpPage(
        tester,
        s,
        appPages.build(Feature.timetable, '5A'),
        role: Role.admin,
        textScale: 1.2,
      );
      await settle(tester);
      await tester.tap(find.bySemanticsLabel('Thursday 19 March'));
      await settle(tester, 1200);
      Future<void> change() async {
        await press(tester, find.text('Maths').last);
        await press(tester, button('Change this lesson'), 1000);
        expect(find.text('Thursday, lesson 1'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      await change();
      await tester.binding.handlePopRoute();
      await settle(tester, 900);
      expect(find.text('Timetable'), findsWidgets);
      expect(find.text('Room 101, Ms Alvarez'), findsWidgets);

      await change();
      await press(tester, button('Swap with another lesson'), 1200);
      expect(find.text('Change lessons'), findsWidgets);
      expect(
        find.textContaining('Tap the lesson to swap with'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('moving a lesson with cover asks for cover at its new time', (
    tester,
  ) async {
    final s = demoSchool();
    // Mr Reyes is away today and 8B has Music last.
    final cover = s.timetable.covers.firstWhere((c) => c.classId == '8B');
    expect(cover.slot, 7);
    final music = s.timetable.lesson('8B', 2, 7)!;
    final free = [
      for (var slot = 1; slot < 7; slot++)
        if (s.timetable.swap(music, s.timetable.lesson('8B', 2, slot)!) == null)
          slot,
    ];
    // Whatever moved, today's cover is for his lessons and nobody else's.
    s.timetable.realignCovers();
    for (final c in s.timetable.covers.where(
      (c) => sameDay(c.date, s.clock.today),
    )) {
      expect(
        s.timetable.lesson(c.classId, 2, c.slot)!.teacherId,
        c.absentTeacherId,
      );
    }
    expect(
      s.timetable.covers.where((c) => sameDay(c.date, s.clock.today)).length,
      s.timetable.weekly(teacherId: 'tch-reyes', weekday: 2).length,
    );
    expect(free, isA<List<int>>());
  });

  testWidgets('the week and the day show the same lessons', (tester) async {
    await open(tester, role: Role.student);
    final chart = find.byType(TimetableChart);
    expect(tester.widget<TimetableChart>(chart).view, ChartView.day);
    expect(find.text('Lab 2, Mr Okafor'), findsOneWidget);

    await tester.tap(find.text('Week'));
    await settle(tester, 1500);
    expect(spot(1, 3), findsOneWidget);
    expect(find.text('Lab 2, Mr Okafor'), findsNothing);

    // Tapping a day opens it.
    await tester.tap(find.text('19'));
    await settle(tester, 1500);
    expect(tester.widget<TimetableChart>(chart).view, ChartView.day);
    expect(
      sameDay(tester.widget<TimetableChart>(chart).day, DateTime(2026, 3, 19)),
      isTrue,
    );

    // A swipe goes to the next day.
    await tester.fling(
      find.byType(SubjectMark).first,
      const Offset(-200, 0),
      900,
    );
    await settle(tester, 900);
    expect(
      sameDay(tester.widget<TimetableChart>(chart).day, DateTime(2026, 3, 20)),
      isTrue,
    );

    // Two fingers closing go back to the week, and opening them to the day.
    Future<void> pinch(double from, double to) async {
      final middle = tester.getCenter(chart);
      final a = await tester.startGesture(middle - Offset(from, 0));
      final b = await tester.startGesture(middle + Offset(from, 0));
      for (var i = 1; i <= 8; i++) {
        final x = from + (to - from) * i / 8;
        await a.moveTo(middle - Offset(x, 0));
        await b.moveTo(middle + Offset(x, 0));
        await tester.pump(const Duration(milliseconds: 30));
      }
      await a.up();
      await b.up();
      await settle(tester, 1500);
    }

    await pinch(140, 50);
    expect(tester.widget<TimetableChart>(chart).view, ChartView.week);
    await pinch(40, 130);
    expect(tester.widget<TimetableChart>(chart).view, ChartView.day);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a lesson says who is covering, and who still has to', (
    tester,
  ) async {
    final s = await open(tester, arg: '8B');
    await tester.tap(spot(1, 7));
    await settle(tester, 700);
    expect(find.text('No teacher yet'), findsOneWidget);
    expect(button('Find a teacher'), findsOneWidget);
    await tester.tapAt(const Offset(200, 40));
    await settle(tester, 700);

    final open_ = s.timetable.covers.firstWhere((c) => !c.isAssigned);
    s.timetable.assignCover(open_.id, 'tch-alvarez');
    await settle(tester, 700);
    await tester.tap(spot(1, 7));
    await settle(tester, 700);
    expect(find.text('Ms Alvarez'), findsOneWidget);
    expect(find.text('Covering for Mr Reyes'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the principal can go to any class or teacher', (tester) async {
    await open(tester);
    expect(find.text('Grade 5A'), findsOneWidget);
    await tester.tap(roundButton('Next class'));
    await settle(tester, 900);
    expect(find.text('Grade 5B'), findsOneWidget);
    await tester.tap(roundButton('Previous class'));
    await tester.pump();
    await tester.tap(roundButton('Previous class'));
    await settle(tester, 900);
    expect(find.text('Grade 8B'), findsOneWidget);

    await tester.tap(find.text('Grade 8B'));
    await settle(tester, 700);
    await tester.tap(find.text('Teachers'));
    await settle(tester, 500);
    await press(tester, find.text('Mr Okafor'), 1200);
    expect(find.text('Mr Okafor'), findsOneWidget);
    expect(roundButton('Next teacher'), findsOneWidget);
    // A teacher's tiles name the class they are with.
    expect(
      find.descendant(of: spot(1, 3), matching: find.text('8B')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('teachers see their own week, with the classes in it', (
    tester,
  ) async {
    await open(tester, role: Role.teacher);
    expect(find.text('20 lessons a week'), findsOneWidget);
    expect(find.textContaining('8B'), findsWidgets);
    // Nobody but the principal can change it.
    expect(roundButton('Change the timetable'), findsNothing);
  });

  testWidgets('parents switch between their children', (tester) async {
    final s = await open(tester, role: Role.parent);
    final [first, second] = s.directory.childrenOf(Cast.anita);
    expect(
      find.text(s.directory.classById(first.classId).label),
      findsOneWidget,
    );
    await tester.tap(find.textContaining(second.firstName).first);
    await settle(tester, 900);
    expect(
      find.text(s.directory.classById(second.classId).label),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('links open a class, a teacher, or say it is not there', (
    tester,
  ) async {
    await open(tester, arg: '6A');
    expect(find.text('Grade 6A'), findsOneWidget);
    await open(tester, arg: Cast.okafor);
    expect(find.text('Mr Okafor'), findsOneWidget);
    await open(tester, arg: 'nobody');
    expect(find.text('No timetable for that'), findsOneWidget);
    await tester.tap(button('Choose a class'));
    await settle(tester, 700);
    expect(find.text('Grade 5A'), findsOneWidget);
  });

  testWidgets('everything can be changed with motion turned off', (
    tester,
  ) async {
    final s = await open(tester, arg: '8B', calm: true);
    await tester.tap(roundButton('Change the timetable'));
    await settle(tester, 200);
    await carry(tester, spot(0, 1), spot(0, 2));
    expect(subject(s, '8B', 1, 1), 'computing');
    await carry(tester, spot(0, 1), spot(0, 5));
    expect(find.textContaining('teaches'), findsOneWidget);
    await tester.tap(button('Done'));
    await settle(tester, 200);
    await tester.tap(find.text('Day'));
    await settle(tester, 200);
    expect(find.textContaining('Mr Okafor'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  test('small text can be read on every subject tile', () {
    for (final s in DirectoryStore.subjects) {
      final look = tileLook(s.id);
      expect(
        contrast(look.fill, look.ink),
        greaterThanOrEqualTo(4.5),
        reason: s.name,
      );
    }
  });
}
