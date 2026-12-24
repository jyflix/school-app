import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/mood.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/progress/badges.dart';
import 'package:school_app/features/progress/mood.dart';
import 'package:school_app/features/progress/pin.dart';
import 'package:school_app/features/progress/planner_row.dart';

import '../support/harness.dart';

/// Opens [feature] as [role] and lets it settle.
Future<School> open(
  WidgetTester tester,
  Feature feature,
  Role role, {
  School? school,
  bool calm = false,
  int ms = 2200,
}) async {
  useScreen(tester, Screens.phone);
  final s = school ?? demoSchool();
  await pumpPage(tester, s, appPages.build(feature), role: role, calm: calm);
  await settle(tester, ms);
  return s;
}

/// Brings something into view and taps it.
Future<void> press(WidgetTester tester, Finder what, [int ms = 1000]) async {
  await tester.ensureVisible(what);
  await settle(tester, 500);
  await tester.tap(what);
  await settle(tester, ms);
}

Finder button(String label) => find.widgetWithText(AppButton, label);

/// The name of the page on top, as [AppNavigation.open] gives it.
String? topPage(WidgetTester tester) {
  String? name;
  tester.state<NavigatorState>(find.byType(Navigator).first).popUntil((r) {
    name = r.settings.name;
    return true;
  });
  return name;
}

void main() {
  setUpAll(loadAppFonts);

  group('mood', () {
    testWidgets('one mood a day, which can be changed', (tester) async {
      final s = await open(tester, Feature.mood, Role.student);
      final today = s.clock.today;
      final before = s.learning.moodsFor(Cast.maya).length;
      expect(find.text('What is it like today?'), findsOneWidget);
      expect(find.text('Fair on 3 of 6 days'), findsOneWidget);

      await press(tester, find.text('Rainy').first);
      expect(s.learning.moodOn(Cast.maya, today)!.level, 2);
      expect(find.text(moodWeather[1].reply), findsOneWidget);
      expect(s.learning.moodsFor(Cast.maya), hasLength(before + 1));

      // A note is kept as it is typed, and survives a change of weather.
      await tester.enterText(find.byType(TextField), 'Lost my scarf');
      await tester.pump();
      expect(s.learning.moodOn(Cast.maya, today)!.note, 'Lost my scarf');
      await press(
        tester,
        find.descendant(
          of: find.byType(MoodPicker),
          matching: find.text('Fair'),
        ),
      );
      final now = s.learning.moodOn(Cast.maya, today)!;
      expect(now.level, 4);
      expect(now.note, 'Lost my scarf');
      expect(s.learning.moodsFor(Cast.maya), hasLength(before + 1));
      expect(find.text('Fair on 4 of 7 days'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a day in the calendar opens its note', (tester) async {
      await open(tester, Feature.mood, Role.student);
      expect(find.text('Forgot my history book').hitTestable(), findsNothing);
      await press(
        tester,
        find.bySemanticsLabel('Tuesday 10 March, Rainy, has a note'),
      );
      expect(find.text('Forgot my history book'), findsOneWidget);
    });

    testWidgets('two stormy days suggest someone to talk to', (tester) async {
      final (s, wait) = tickingSchool(DateTime(2026, 3, 16, 10, 24));
      s.learning.logMood(Cast.maya, 1);
      await open(tester, Feature.mood, Role.student, school: s);
      expect(find.textContaining('stormy days in a row'), findsNothing);
      await tester.pumpWidget(const SizedBox());

      wait(const Duration(days: 1));
      s.learning.logMood(Cast.maya, 1);
      await open(tester, Feature.mood, Role.student, school: s);
      expect(find.text('2 stormy days in a row'), findsOneWidget);
      await press(tester, button('Write to Mr Okafor'));
      expect(topPage(tester), Feature.chat.name);
    });

    test('a run of storms lasts over a weekend, not a holiday', () {
      MoodEntry on(int day, int level) => MoodEntry(
        studentId: Cast.maya,
        date: DateTime(2026, 3, day),
        level: level,
      );
      final monday = DateTime(2026, 3, 16);
      expect(stormyDays([on(16, 1), on(13, 1), on(12, 1)], monday), 3);
      expect(stormyDays([on(16, 1), on(13, 3), on(12, 1)], monday), 1);
      expect(stormyDays([on(12, 1), on(11, 1)], monday), 0);
      expect(stormyDays([], monday), 0);
    });
  });

  group('planner', () {
    List<PlannerTask> tasks(School s, [String id = Cast.maya]) =>
        s.learning.tasksFor(id);
    PlannerTask task(School s, String title) =>
        tasks(s).firstWhere((t) => t.title == title);

    testWidgets('an empty task is refused, a real one is added', (
      tester,
    ) async {
      final s = await open(tester, Feature.planner, Role.student);
      final before = tasks(s).length;
      await tester.tap(roundButton('Add to list'));
      await settle(tester, 600);
      expect(find.text('Write what you need to do first.'), findsOneWidget);
      expect(tasks(s), hasLength(before));

      await tester.enterText(find.byType(TextField), '  Find my scarf ');
      await tester.pump();
      expect(find.text('Write what you need to do first.'), findsNothing);
      await tester.tap(find.widgetWithText(Choices<int>, 'Tomorrow'));
      await tester.tap(
        find.descendant(
          of: find.byType(Choices<int>),
          matching: find.text('Tomorrow'),
        ),
      );
      await tester.pump();
      await tester.tap(roundButton('Add to list'));
      await settle(tester, 900);
      expect(task(s, 'Find my scarf').due, DateTime(2026, 3, 18));
      expect(find.text('Added for tomorrow'), findsOneWidget);
      expect(find.widgetWithText(TaskRow, 'Find my scarf'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a ticked task folds away into Done, and comes back', (
      tester,
    ) async {
      final s = await open(tester, Feature.planner, Role.student);
      const title = 'Practise clarinet for 20 minutes';
      await tester.tap(find.bySemanticsLabel('Tick off $title'));
      await tester.pump();
      // Saved at once, while the row is still there to be crossed out.
      expect(task(s, title).done, isTrue);
      expect(find.widgetWithText(TaskRow, title), findsOneWidget);
      await settle(tester, 2000);
      expect(find.widgetWithText(TaskRow, title), findsNothing);

      await press(tester, find.text('Done'));
      expect(find.widgetWithText(DoneRow, title), findsOneWidget);
      await press(tester, find.bySemanticsLabel('$title, done'));
      expect(task(s, title).done, isFalse);
      expect(find.widgetWithText(TaskRow, title), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a tick can be taken back while the row folds', (tester) async {
      final s = await open(tester, Feature.planner, Role.student);
      const title = 'Return library book';
      await tester.tap(find.bySemanticsLabel('Tick off $title'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.bySemanticsLabel('$title, done'));
      await settle(tester, 2000);
      expect(task(s, title).done, isFalse);
      expect(find.widgetWithText(TaskRow, title), findsOneWidget);
    });

    testWidgets('swiping deletes, and Undo restores', (tester) async {
      final s = await open(tester, Feature.planner, Role.student);
      const title = 'Return library book';
      final id = task(s, title).id;
      await tester.ensureVisible(find.text(title));
      await tester.drag(find.text(title), const Offset(-320, 0));
      await settle(tester, 1200);
      expect(tasks(s).any((t) => t.id == id), isFalse);
      expect(find.text('Deleted from your list'), findsOneWidget);
      await tester.tap(find.text('Undo'));
      await settle(tester, 1200);
      expect(task(s, title).id, id);
      expect(find.widgetWithText(TaskRow, title), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a task can be changed or deleted from its sheet', (
      tester,
    ) async {
      final s = await open(tester, Feature.planner, Role.student);
      await press(tester, find.text('Return library book'));
      final field = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(TextField),
      );
      final words = field.evaluate().isEmpty
          ? find.byType(TextField).last
          : field;
      await tester.enterText(words, ' ');
      await tester.tap(button('Save changes'));
      await settle(tester, 300);
      expect(
        find.text('Write what you need to do, or delete it.'),
        findsOneWidget,
      );
      await tester.enterText(words, 'Return both library books');
      await tester.tap(button('Save changes'));
      await settle(tester, 1000);
      expect(tasks(s).any((t) => t.title == 'Return library book'), isFalse);
      expect(task(s, 'Return both library books').due, DateTime(2026, 3, 18));

      await press(tester, find.text('Return both library books'));
      await tester.tap(button('Delete task'));
      await settle(tester, 1000);
      expect(
        tasks(s).any((t) => t.title == 'Return both library books'),
        isFalse,
      );
      expect(find.text('Undo'), findsOneWidget);
    });

    testWidgets('finished tasks can be cleared, and brought back', (
      tester,
    ) async {
      final s = await open(tester, Feature.planner, Role.student);
      final before = tasks(s).length;
      await press(tester, find.text('Done'));
      await press(tester, button('Clear finished'));
      expect(tasks(s).where((t) => t.done), isEmpty);
      await tester.tap(find.text('Undo'));
      await settle(tester, 800);
      expect(tasks(s), hasLength(before));
    });

    testWidgets('homework is there to open, not to tick', (tester) async {
      final s = await open(tester, Feature.planner, Role.student);
      final due = s.homework.openFor(Cast.maya);
      expect(find.byType(HomeworkRow), findsNWidgets(due.length));
      expect(
        find.bySemanticsLabel('Tick off ${due.first.title}'),
        findsNothing,
      );
      await press(tester, find.text(due.first.title));
      expect(topPage(tester), Feature.homework.name);
    });

    testWidgets('what was missed comes first, and is called overdue', (
      tester,
    ) async {
      final (s, wait) = tickingSchool();
      wait(const Duration(days: 3));
      await open(tester, Feature.planner, Role.student, school: s);
      final overdue = tester.getTopLeft(find.text('Overdue')).dy;
      final today = find.descendant(
        of: find.byType(TaskRow),
        matching: find.text('Practise clarinet for 20 minutes'),
      );
      expect(tester.getTopLeft(today).dy, greaterThan(overdue));
      expect(find.text('Today').hitTestable(), findsWidgets);
    });

    testWidgets('every other role keeps a private list of its own', (
      tester,
    ) async {
      for (final role in Role.values.where((r) => r != Role.student)) {
        final s = await open(tester, Feature.planner, role, ms: 900);
        expect(find.text('Nothing on your list'), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'Order chalk');
        await tester.pump();
        await tester.tap(roundButton('Add to list'));
        await settle(tester, 900);
        expect(
          tasks(s, Cast.demoFor[role]!).single.title,
          'Order chalk',
          reason: role.name,
        );
        expect(tasks(s).any((t) => t.title == 'Order chalk'), isFalse);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('with motion off a tick moves the task straight away', (
      tester,
    ) async {
      final s = await open(tester, Feature.planner, Role.student, calm: true);
      const title = 'Return library book';
      await tester.tap(find.bySemanticsLabel('Tick off $title'));
      await tester.pump();
      await tester.pump();
      expect(task(s, title).done, isTrue);
      expect(find.widgetWithText(TaskRow, title), findsNothing);
      expect(find.widgetWithText(DoneRow, title), findsOneWidget);
    });
  });

  group('badges', () {
    testWidgets('a badge opens large, tilts, and closes', (tester) async {
      final s = await open(tester, Feature.achievements, Role.student);
      final awards = s.recognition.badgesFor(Cast.maya);
      final earned = awards.where((a) => a.earned).toList();
      expect(find.text('${earned.length} of 12 earned'), findsOneWidget);

      // Holding and moving tilts it where it is, without opening it.
      final pin = find.descendant(
        of: find.byType(PinBoard),
        matching: find.byType(Pin),
      );
      final hold = await tester.startGesture(tester.getCenter(pin.first));
      await tester.pump(const Duration(milliseconds: 700));
      await hold.moveBy(const Offset(24, -10));
      await settle(tester, 300);
      await hold.up();
      await settle(tester, 900);
      expect(topPage(tester), isNot('badge'));

      await press(tester, find.text(earned.first.name));
      expect(topPage(tester), 'badge');
      expect(find.text('You earned this one.'), findsOneWidget);
      await tester.drag(find.text('Drag to tilt it'), const Offset(80, -40));
      await settle(tester, 1200);
      await tester.tap(roundButton('Close'));
      await settle(tester, 700);
      expect(topPage(tester), isNot('badge'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('one still to earn says what is left, and where to go', (
      tester,
    ) async {
      await open(tester, Feature.achievements, Role.student);
      await press(tester, find.text('Deep work'));
      expect(find.textContaining('to go'), findsOneWidget);
      await press(tester, find.text('Start a focus session'));
      expect(topPage(tester), Feature.focus.name);
    });

    testWidgets('a parent is not sent to do it for them', (tester) async {
      await open(tester, Feature.achievements, Role.parent);
      await press(tester, find.text('Deep work'));
      expect(find.text('Start a focus session'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('merits show who gave them, and new ones at once', (
      tester,
    ) async {
      final s = await open(tester, Feature.achievements, Role.student);
      final merits = s.recognition.meritsFor(Cast.maya);
      expect(find.text(merits.last.reason), findsNothing);
      await press(tester, button('Show all ${merits.length}'));
      expect(find.text(merits.last.reason), findsWidgets);

      s.recognition.award(
        studentId: Cast.maya,
        givenBy: Cast.demoFor[Role.teacher]!,
        points: 2,
        reason: 'Tidied the lab',
      );
      await settle(tester, 900);
      expect(find.text('Tidied the lab'), findsOneWidget);
      expect(
        find.bySemanticsLabel('${s.recognition.pointsOf(Cast.maya)}'),
        findsOneWidget,
      );
    });

    testWidgets('a student with nothing yet is not told off', (tester) async {
      final s = demoSchool();
      final fresh = s.directory.enrol(
        name: 'Noor Haddad',
        classId: '8B',
        guardianName: 'Lina Haddad',
        guardianPhone: '555 0199',
      );
      s.session.signInAs(fresh.id);
      for (final feature in [
        Feature.progress,
        Feature.reportCard,
        Feature.exams,
        Feature.attendance,
        Feature.achievements,
        Feature.houses,
        Feature.mood,
        Feature.planner,
      ]) {
        await open(tester, feature, Role.student, school: s, ms: 4200);
        expect(tester.takeException(), isNull, reason: feature.name);
        await shot(tester, 'new-${feature.name}');
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('house race', () {
    testWidgets('keeps the winner back until the end', (tester) async {
      final s = await open(tester, Feature.houses, Role.student, ms: 1500);
      final race = s.recognition.houseRace;
      final lead = race.first.points - race[1].points;
      expect(find.text('Standings'), findsOneWidget);
      await settle(tester, 3000);
      expect(find.text('Your house leads by $lead points'), findsOneWidget);
      expect(find.text('${race.first.points}'), findsOneWidget);

      await press(tester, roundButton('Run the race again'), 600);
      expect(find.text('Standings'), findsOneWidget);
      await settle(tester, 4500);
      expect(find.text('Your house leads by $lead points'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('is told, not run, with motion off', (tester) async {
      await open(tester, Feature.houses, Role.admin, calm: true, ms: 300);
      expect(find.textContaining('leads by'), findsOneWidget);
      expect(roundButton('Run the race again'), findsNothing);
    });

    testWidgets('top students, by house and by class', (tester) async {
      final s = await open(tester, Feature.houses, Role.teacher, ms: 4800);
      final best = s.recognition.leaders(classId: '5A').firstOrNull;
      await press(tester, find.text('By class'));
      // A class teacher starts with their own class.
      final own = s.recognition.leaders(classId: '8B', take: 5);
      expect(find.text(own.first.student.name), findsOneWidget);
      await press(tester, find.text('5A'));
      expect(
        best == null
            ? find.text('Nobody in 5A has merit points yet.')
            : find.text(best.student.name),
        findsOneWidget,
      );
      await press(tester, button('Give merits'));
      expect(topPage(tester), Feature.merits.name);
    });
  });

  group('overview', () {
    testWidgets('says what changed and opens every part', (tester) async {
      final s = await open(tester, Feature.progress, Role.student);
      expect(find.text('Up 4 points since Unit test 1'), findsOneWidget);
      expect(
        find.text(
          'Spanish changed the most, up 9 points since Unit test 1. '
          'History went down 3 points.',
        ),
        findsOneWidget,
      );
      expect(find.text('Spanish, up 9'), findsOneWidget);
      expect(find.text('${s.recognition.pointsOf(Cast.maya)}'), findsOneWidget);
      final earned = s.recognition
          .badgesFor(Cast.maya)
          .where((b) => b.earned)
          .length;
      for (final (label, page) in [
        ('Open the report card', Feature.reportCard),
        ('Merit points', Feature.houses),
        ('$earned of 12 badges', Feature.achievements),
      ]) {
        await press(tester, find.text(label));
        expect(topPage(tester), page.name, reason: label);
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await settle(tester, 700);
      }
      expect(tester.takeException(), isNull);
    });
  });
}
