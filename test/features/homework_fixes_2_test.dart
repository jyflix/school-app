import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/homework/marking_sheet.dart';
import 'package:school_app/features/homework/marking_tools.dart';
import 'package:school_app/features/homework/page_turn.dart';
import 'package:school_app/features/homework/paper_pile.dart';
import 'package:school_app/features/homework/score_ruler.dart';

import '../crawl/crawl.dart';
import '../support/harness.dart';

const _reader = Reader('a phone', Screens.phone);
const _small = Reader('a small phone', Screens.small, top: 20, bottom: 0);
const _calm = Reader('motion off', Screens.phone, calm: true);

Future<void> _open(WidgetTester tester, String link) async {
  final context = tester
      .state<NavigatorState>(find.byType(Navigator).last)
      .context;
  context.openLink(link);
  await settle(tester, 1200);
}

Future<void> _show(WidgetTester tester, Finder what, [double at = .5]) async {
  await Scrollable.ensureVisible(tester.element(what), alignment: at);
  await tester.pump();
}

Future<void> _signIn(WidgetTester tester, School school, String who) async {
  school.session.signInAs(who);
  await settle(tester, 1500);
}

/// Homework for 8B with work from the first [count] of its students.
(Homework, List<Student>) _handedIn(
  School school,
  int count, {
  Duration dueIn = const Duration(days: 2),
}) {
  final homework = school.homework.assign(
    classId: '8B',
    subjectId: 'science',
    teacherId: Cast.okafor,
    title: 'Why the sky is blue',
    brief: 'Explain it to someone in Grade 5.',
    dueOn: school.clock.now.add(dueIn),
  );
  final students = school.directory.studentsIn('8B').take(count).toList();
  for (final s in students) {
    school.homework.submit(homework.id, s.id, text: 'Blue light scatters.');
  }
  return (homework, students);
}

double? _score(WidgetTester tester) =>
    tester.widget<ScoreRuler>(find.byType(ScoreRuler)).value;

int _strokes(WidgetTester tester) =>
    tester.widget<MarkingSheet>(find.byType(MarkingSheet)).strokes.length;

/// Where the middle of the page in the air is drawn.
Offset _flying(WidgetTester tester) {
  late Offset at;
  expect(
    find.descendant(
      of: find.byType(PageTurn),
      matching: find.byType(CustomPaint),
    ),
    paints..something((method, arguments) {
      if (method != #translate) return false;
      at = Offset(arguments[0] as double, arguments[1] as double);
      return true;
    }),
  );
  return at;
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('scrolling past the ruler leaves the score alone', (
    tester,
  ) async {
    final school = await openApp(tester, Role.teacher, _small);
    final (homework, _) = _handedIn(school, 1);
    await _open(tester, 'marking:${homework.id}');
    await _show(tester, find.byType(ScoreRuler));
    await tester.tap(find.byType(ScoreRuler));
    await settle(tester, 500);
    expect(_score(tester), 10);

    final page = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    final before = page.pixels;
    final ruler = tester.getRect(find.byType(ScoreRuler));
    final finger = await tester.startGesture(
      Offset(ruler.right - 40, ruler.center.dy),
    );
    // A finger rests a moment before it moves.
    await tester.pump(const Duration(milliseconds: 160));
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(const Offset(0, 10));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await finger.up();
    await settle(tester, 700);
    expect(page.pixels, isNot(before));
    expect(_score(tester), 10);

    // Sliding along it still works.
    await _show(tester, find.byType(ScoreRuler));
    await tester.dragFrom(
      tester.getCenter(find.byType(ScoreRuler)),
      const Offset(60, 0),
    );
    await settle(tester, 500);
    expect(_score(tester), greaterThan(12));
  });

  for (final tool in MarkTool.values) {
    testWidgets('a tap that puts the keyboard away leaves no mark: '
        '${tool.label}', (tester) async {
      final school = await openApp(tester, Role.teacher, _reader);
      final (homework, _) = _handedIn(school, 1);
      await _open(tester, 'marking:${homework.id}');
      await tester.tap(
        find.byWidgetPredicate((w) => w is Pressable && w.label == tool.label),
      );
      await settle(tester, 400);
      final comment = find.byType(EditableText);
      await _show(tester, comment, .8);
      await tester.tap(comment);
      tester.view.viewInsets = const FakeViewPadding(bottom: 336);
      await settle(tester, 900);
      expect(tester.testTextInput.isVisible, isTrue);

      final page = tester.getRect(find.byType(PenPad));
      await tester.tapAt(Offset(page.center.dx, page.bottom - 12));
      tester.view.viewInsets = FakeViewPadding.zero;
      await settle(tester, 900);
      expect(_strokes(tester), 0);
      expect(tester.testTextInput.isVisible, isFalse);

      // With the keyboard gone the same tap is meant for the page.
      await _show(tester, find.byType(PenPad), .2);
      await tester.tapAt(tester.getRect(find.byType(PenPad)).center);
      await settle(tester, 700);
      expect(_strokes(tester), 1);
      expect(tester.takeException(), isNull);
    });
  }

  for (final reader in [_reader, _calm]) {
    testWidgets('a double tap on Return is only about one page: '
        '${reader.name}', (tester) async {
      final school = await openApp(tester, Role.teacher, reader);
      final (homework, students) = _handedIn(school, 3);
      await _open(tester, 'marking:${homework.id}');
      await tester.tap(find.byType(ScoreRuler));
      await settle(tester, 700);
      final back = find.textContaining('Return to ');
      await tester.tap(back);
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tap(back);
      await settle(tester, 300);
      expect(find.textContaining('to give a score'), findsNothing);

      // Meant this time, and there is no score on this page yet.
      await settle(tester, 1500);
      expect(find.text('Return to ${students[1].firstName}'), findsOneWidget);
      await tester.tap(back);
      await settle(tester, 700);
      expect(find.textContaining('to give a score'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a double tap on the last page does not leave the desk', (
    tester,
  ) async {
    final school = await openApp(
      tester,
      Role.teacher,
      const Reader('small', Screens.small, calm: true, top: 20, bottom: 0),
    );
    final (homework, _) = _handedIn(school, 1);
    await _open(tester, 'marking:${homework.id}');
    await _show(tester, find.byType(ScoreRuler));
    await tester.tap(find.byType(ScoreRuler));
    await settle(tester, 500);
    final back = tester.getCenter(find.textContaining('Return to '));
    await tester.tapAt(back);
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('One page marked'), findsOneWidget);
    // Wherever it falls, on a small screen that can be another button.
    for (final button in find.byType(AppButton).evaluate()) {
      await tester.tapAt(
        (button.renderObject! as RenderBox).localToGlobal(
          const Offset(150, 20),
        ),
      );
    }
    await settle(tester, 700);
    expect(find.text('One page marked'), findsOneWidget);
  });

  testWidgets('the last page lands on the pile', (tester) async {
    final school = await openApp(tester, Role.teacher, _reader);
    final (homework, _) = _handedIn(school, 1);
    await _open(tester, 'marking:${homework.id}');
    await tester.tap(find.byType(ScoreRuler));
    await settle(tester, 700);
    await tester.tap(find.textContaining('Return to '));
    await tester.pump();
    await tester.pump();
    final lands = PageTurn.duration.inMilliseconds * PageTurn.landsAt;
    for (var ms = 20; ms < lands; ms += 20) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    final pile = tester.getCenter(find.byType(LandingPile));
    expect((_flying(tester) - pile).distance, lessThan(12));
    await settle(tester, 700);
    expect(tester.getCenter(find.byType(LandingPile)), pile);
  });

  testWidgets('the end of a stack says who can read the marks', (tester) async {
    final school = await openApp(tester, Role.teacher, _calm);
    for (final (count, line) in [
      (1, 'can see what you wrote.'),
      (2, 'Each student can see their own marks.'),
    ]) {
      final (homework, students) = _handedIn(school, count);
      await _open(tester, 'marking:${homework.id}');
      for (var i = 0; i < count; i++) {
        await tester.tap(find.byType(ScoreRuler));
        await settle(tester, 700);
        await tester.tap(find.textContaining('Return to '));
        await settle(tester, 700);
      }
      expect(
        find.text(count == 1 ? '${students.single.firstName} $line' : line),
        findsOneWidget,
      );
      await tester.tap(find.text('Done'));
      await settle(tester, 700);
    }
  });

  testWidgets('late work says so wherever it is met', (tester) async {
    final school = await openApp(tester, Role.student, _reader);
    final (late, _) = _handedIn(school, 0, dueIn: const Duration(minutes: -3));
    final (punctual, _) = _handedIn(school, 0);
    for (final h in [late, punctual]) {
      school.homework.submit(h.id, Cast.maya, text: 'Blue light scatters.');
    }
    final tag = find.descendant(of: topPage, matching: find.text('Late'));
    final teachers = [(late, findsOneWidget), (punctual, findsNothing)];

    for (final (who, of) in [(Cast.maya, ''), (Cast.anita, '/stu-maya')]) {
      if (who != Cast.maya) await _signIn(tester, school, who);
      await _open(tester, 'homework:${late.id}$of');
      expect(
        find.text('Today, 10:24\u00A0am, after it was due'),
        findsOneWidget,
      );
      await shot(tester, 'late-$who');
      await _open(tester, 'homework:${punctual.id}$of');
      expect(find.text('Today, 10:24\u00A0am'), findsOneWidget);
    }

    await _signIn(tester, school, Cast.okafor);
    for (final (homework, expected) in teachers) {
      await _open(tester, 'marking:${homework.id}');
      expect(tag, expected, reason: 'under the pen');
      if (homework == late) await shot(tester, 'late-marking');
      school.homework.returnWork(homework.id, Cast.maya, score: 12);
      await _open(tester, 'homework:${homework.id}');
      expect(tag, expected, reason: 'on the list, once it is marked');
      if (homework == late) await shot(tester, 'late-list');
      await _open(tester, 'marking:${homework.id}/${Cast.maya}');
      expect(tag, expected, reason: 'looking back');
    }
    await _signIn(tester, school, Cast.maya);
    for (final (homework, expected) in teachers) {
      await _open(tester, 'homework:${homework.id}');
      expect(tag, expected, reason: 'on the page Maya gets back');
    }
    expect(tester.takeException(), isNull);
  });
}
