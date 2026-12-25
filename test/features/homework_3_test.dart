import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/data/seed/seed_learning.dart' show RedPen;
import 'package:school_app/features/homework/marking_sheet.dart';
import 'package:school_app/features/homework/page_turn.dart';
import 'package:school_app/features/homework/score_ruler.dart';
import 'package:school_app/features/homework/sheet.dart';

import '../crawl/crawl.dart';
import '../support/harness.dart';

const _reader = Reader('a phone', Screens.phone);
const _tablet = Reader('a tablet', Screens.tablet);

Future<void> _open(WidgetTester tester, String link) async {
  final context = tester
      .state<NavigatorState>(find.byType(Navigator).last)
      .context;
  context.openLink(link);
  await settle(tester, 1200);
}

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate((w) => w is AppField && w.label == label),
  matching: find.byType(TextField),
);

Future<void> _tapInView(WidgetTester tester, Finder what) async {
  // In the middle, clear of the bars at the top and the bottom.
  await Scrollable.ensureVisible(tester.element(what), alignment: .5);
  await tester.pump();
  await tester.tap(what);
  await settle(tester, 500);
}

/// Homework for one class with work from the first [count] of its students.
(Homework, List<Student>) _handedIn(School school, int count) {
  final homework = school.homework.assign(
    classId: '8B',
    subjectId: 'science',
    teacherId: Cast.okafor,
    title: 'Why the sky is blue',
    brief: 'Explain it to someone in Grade 5.',
    dueOn: school.clock.now.add(const Duration(days: 2)),
  );
  final students = school.directory.studentsIn('8B').take(count).toList();
  for (final (i, s) in students.indexed) {
    school.homework.submit(
      homework.id,
      s.id,
      text: [
        'Sunlight is made of every colour. Blue light bounces off the air '
            'more than red light does, so blue reaches us from every side.',
        'The air scatters short waves most. Blue is short, so the sky looks '
            'blue. At sunset the light has further to go and only red is left.',
        'Because of the sea.',
      ][i % 3],
    );
  }
  return (homework, students);
}

void main() {
  setUpAll(loadAppFonts);

  group('setting homework:', () {
    testWidgets('it reaches the class, with the day of their next lesson', (
      tester,
    ) async {
      final school = await openApp(tester, Role.teacher, _reader);
      await _open(tester, 'homework');
      await tester.tap(find.text('Set homework'));
      await settle(tester, 900);

      // Nothing filled in: it stays, and says what is missing by each field.
      await tester.tap(find.widgetWithText(AppButton, 'Set homework'));
      await settle(tester, 700);
      expect(find.text('Pick a class.'), findsOneWidget);
      expect(find.text('Give it a title.'), findsOneWidget);
      expect(find.text('Say what to do.'), findsOneWidget);
      await shot(tester, 'form-refused');

      await _tapInView(tester, find.text('8B'));
      await tester.enterText(_field('Title'), 'Why the sky is blue');
      await tester.enterText(
        _field('What to do'),
        'Explain it to someone in Grade 5.',
      );
      await settle(tester, 500);
      expect(find.text('Pick a class.'), findsNothing);
      expect(find.text('Give it a title.'), findsNothing);
      await shot(tester, 'form-filled');
      final before = school.homework.forClass('8B').length;
      await tester.tap(find.text('Set for 8B'));
      await settle(tester, 700);
      await shot(tester, 'form-done');

      expect(school.homework.forClass('8B'), hasLength(before + 1));
      final made = school.homework.forTeacher(Cast.okafor).first;
      expect(made.title, 'Why the sky is blue');
      expect(isSchoolDay(made.dueOn), isTrue);
      expect(
        school.timetable
            .classDay('8B', made.dueOn)
            .where((l) => l.lesson.subjectId == 'science')
            .map((l) => l.period.start),
        contains(made.dueOn.hour * 60 + made.dueOn.minute),
        reason: 'due at the start of their next science lesson',
      );
      // Back on the list, with the new one at the top.
      expect(find.text('Why the sky is blue'), findsOneWidget);

      school.session.signInAs(Cast.maya);
      await settle(tester, 1500);
      await _open(tester, 'homework:${made.id}');
      expect(find.text('Explain it to someone in Grade 5.'), findsOneWidget);
      expect(find.text('Hand in'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('half a form is not thrown away without asking', (
      tester,
    ) async {
      final school = await openApp(tester, Role.teacher, _reader);
      final before = school.homework.forTeacher(Cast.okafor).length;
      await _open(tester, 'homework:new-7A');
      expect(find.text('Set for 7A'), findsOneWidget);
      await tester.enterText(_field('Title'), 'Half a thought');
      await tester.pump();
      await tester.tap(roundButton('Back'));
      await settle(tester, 700);
      expect(find.text('Leave without setting it?'), findsOneWidget);
      await tester.tap(find.text('Keep writing'));
      await settle(tester, 700);
      expect(find.text('Half a thought'), findsWidgets);
      await tester.tap(roundButton('Back'));
      await settle(tester, 700);
      await tester.tap(find.text('Leave'));
      await settle(tester, 900);
      expect(find.text('Set for 7A'), findsNothing);
      expect(school.homework.forTeacher(Cast.okafor), hasLength(before));
    });
  });

  testWidgets('a nudge goes to everyone who has not handed it in', (
    tester,
  ) async {
    final school = await openApp(tester, Role.teacher, _reader);
    const id = 'hw-8b-lab';
    final missing = [
      for (final s in school.directory.studentsIn('8B'))
        if (school.homework.submission(id, s.id)?.state
            case null || SubmissionState.draft)
          s.id,
    ];
    expect(missing, contains(Cast.maya));
    expect(school.homework.nudgedAt(id), isNull);
    await _open(tester, 'homework:$id');
    await shot(tester, 'detail-missing');
    await _tapInView(tester, find.text('Remind ${missing.length} students'));
    await settle(tester, 500);
    await shot(tester, 'detail-reminded');
    expect(find.text('Reminded today at 10:24\u00A0am'), findsOneWidget);
    expect(school.homework.nudgedAt(id), school.clock.now);
    for (final s in missing) {
      final news = school.inbox.forPerson(s).first;
      expect(news.title, 'Still to hand in');
      expect(news.link, 'homework:$id');
    }
  });

  group('marking:', () {
    testWidgets('strokes, score and comment all reach the student', (
      tester,
    ) async {
      final school = await openApp(tester, Role.teacher, _reader);
      final (homework, students) = _handedIn(school, 3);
      await _open(tester, 'marking:${homework.id}');
      expect(find.text('1 of 3'), findsOneWidget);
      final first = students.first;
      final page = find.byType(PenPad);

      // A tick, by tapping.
      await tester.tapAt(tester.getTopLeft(page) + const Offset(290, 70));
      await settle(tester, 400);
      // A line, with the pen.
      await tester.tap(find.bySemanticsLabel('Red pen'));
      await settle(tester, 400);
      final stroke = await tester.startGesture(
        tester.getTopLeft(page) + const Offset(40, 82),
      );
      for (var i = 0; i < 14; i++) {
        await stroke.moveBy(const Offset(12, .6));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await stroke.up();
      await tester.pump();
      await shot(tester, 'marking-drawn');

      // The score, along the ruler and then by a step.
      final ruler = find.byType(ScoreRuler);
      await tester.tapAt(tester.getCenter(ruler));
      await settle(tester, 700);
      await tester.tap(roundButton('Half a point more'));
      await settle(tester, 300);
      expect(find.bySemanticsLabel('10.5 out of 20'), findsOneWidget);

      // The comment, by a quick phrase and by hand.
      await _tapInView(tester, find.text('Clear explanation'));
      final comment = find.descendant(
        of: find.byType(MarkingSheet),
        matching: find.byType(TextField),
      );
      await tester.enterText(comment, 'Clear explanation. Now draw it for me.');
      await settle(tester, 400);
      await shot(tester, 'marking-ready');

      await tester.tap(find.text('Return to ${first.firstName}'));
      await tester.pump();
      await tester.pump();
      expect(find.byType(PageTurn), findsOneWidget);
      const frames = 15;
      for (var i = 0; i < frames; i++) {
        await shot(tester, 'turn-${'$i'.padLeft(2, '0')}');
        await tester.pump(PageTurn.duration ~/ frames);
      }
      await settle(tester, 700);
      await shot(tester, 'turn-end');
      expect(find.byType(PageTurn), findsNothing);
      expect(find.text('2 of 3'), findsOneWidget);
      expect(find.text('Return to ${students[1].firstName}'), findsOneWidget);

      final work = school.homework.submission(homework.id, first.id)!;
      expect(work.state, SubmissionState.returned);
      expect(work.score, 10.5);
      expect(work.comment, 'Clear explanation. Now draw it for me.');
      expect(work.strokes, hasLength(2));
      // The next page starts clean.
      expect(find.text('Clear explanation. Now draw it for me.'), findsNothing);
      expect(find.bySemanticsLabel(RegExp('No score yet')), findsOneWidget);

      school.session.signInAs(first.id);
      await settle(tester, 1500);
      await _open(tester, 'homework:${homework.id}');
      expect(
        find.bySemanticsLabel(
          RegExp(
            'Marked 10.5 out of 20. Clear explanation. Now draw it for me. '
            'Mr Okafor, today',
          ),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('a quick hand is neither held up nor sent too far', (
      tester,
    ) async {
      final school = await openApp(tester, Role.teacher, _reader);
      final (homework, students) = _handedIn(school, 3);
      SubmissionState state(int i) =>
          school.homework.submission(homework.id, students[i].id)!.state;
      Future<void> give() async {
        await tester.tapAt(tester.getCenter(find.byType(ScoreRuler)));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(find.textContaining('Return to '));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
      }

      await _open(tester, 'marking:${homework.id}');
      await give();
      expect(state(0), SubmissionState.returned);

      // A double tap must not touch the page underneath, or scold for it.
      await tester.tap(find.textContaining('Return to '));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(PageTurn), findsOneWidget);
      expect(state(1), SubmissionState.submitted);
      expect(find.textContaining('to give a score'), findsNothing);

      // The first page is still in the air when the second goes back.
      await give();
      expect(state(1), SubmissionState.returned);
      expect(find.byType(PageTurn), findsOneWidget);
      await settle(tester, 1500);
      expect(find.byType(PageTurn), findsNothing);
      expect(find.text('3 of 3'), findsOneWidget);
      expect(state(2), SubmissionState.submitted);
      expect(tester.takeException(), isNull);
    });

    testWidgets('marks that have gone back can be changed', (tester) async {
      final school = await openApp(tester, Role.teacher, _reader);
      final (homework, students) = _handedIn(school, 2);
      final maya = students.first;
      school.homework.returnWork(
        homework.id,
        maya.id,
        score: 4,
        comment: 'Clear explanation.',
        strokes: [RedPen.tick(.86, .2)],
      );
      Submission work() => school.homework.submission(homework.id, maya.id)!;

      await _open(tester, 'marking:${homework.id}/${maya.id}');
      await shot(tester, 'marked-page');
      await tester.tap(find.text('Change the marks'));
      await settle(tester, 900);
      // It starts from the marks that are there, and leaving is no loss.
      expect(find.text('Clear explanation.'), findsWidgets);
      expect(find.text('4 out of 20'), findsNothing);
      await shot(tester, 'change-marks');
      await tester.tap(roundButton('Close'));
      await settle(tester, 700);
      expect(find.text('Keep the old marks?'), findsNothing);
      expect(work().score, 4);

      await tester.tap(find.text('Change the marks'));
      await settle(tester, 900);
      await tester.tapAt(tester.getCenter(find.byType(ScoreRuler)));
      await tester.pump(const Duration(milliseconds: 50));
      // Now there is something to lose.
      await tester.tap(roundButton('Close'));
      await settle(tester, 700);
      expect(find.text('Keep the old marks?'), findsOneWidget);
      await tester.tap(find.text('Keep marking'));
      await settle(tester, 700);
      await tester.tap(find.text('Return to ${maya.firstName}'));
      await settle(tester, 900);
      expect(work().score, 10);
      expect(work().state, SubmissionState.returned);
      expect(work().strokes, hasLength(1));
      expect(
        find.text('${maya.firstName} can see the new marks'),
        findsOneWidget,
      );
      // Back on the page, with the new score on it.
      expect(find.text('Change the marks'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('10 out of 20')), findsWidgets);
      await shot(tester, 'marked-again');
      // The other page is still waiting, untouched.
      expect(
        school.homework.submission(homework.id, students[1].id)!.state,
        SubmissionState.submitted,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('homework nobody has handed in opens on who to wait for', (
      tester,
    ) async {
      final school = await openApp(tester, Role.teacher, _reader);
      final (homework, _) = _handedIn(school, 0);
      final size = school.directory.studentsIn('8B').length;
      await _open(tester, 'marking:${homework.id}');
      expect(find.text('All marked'), findsNothing);
      expect(find.text('of $size handed in'), findsOneWidget);
      expect(find.text('Remind $size students'), findsOneWidget);
    });

    testWidgets('a page cannot go back without a score', (tester) async {
      final school = await openApp(tester, Role.teacher, _reader);
      final (homework, students) = _handedIn(school, 1);
      await _open(tester, 'marking:${homework.id}/${students.single.id}');
      await tester.tap(find.text('Return to ${students.single.firstName}'));
      await settle(tester, 700);
      const refusal = 'Slide the pen along the ruler to give a score.';
      expect(find.text(refusal), findsOneWidget);
      await shot(tester, 'marking-refused');
      expect(
        school.homework.submission(homework.id, students.single.id)!.state,
        SubmissionState.submitted,
      );
      await tester.tap(roundButton('Half a point less'));
      await settle(tester, 500);
      expect(find.text(refusal), findsNothing);
      expect(find.bySemanticsLabel('20 out of 20'), findsOneWidget);
    });

    testWidgets('a refusal on a small phone brings the ruler to hand', (
      tester,
    ) async {
      final school = await openApp(
        tester,
        Role.teacher,
        const Reader('a small phone', Screens.small, textScale: 1.6),
      );
      final (homework, students) = _handedIn(school, 1);
      await _open(tester, 'marking:${homework.id}');
      final ruler = find.byType(ScoreRuler).hitTestable();
      expect(ruler, findsNothing);
      await tester.tap(find.text('Return to ${students.single.firstName}'));
      await settle(tester, 900);
      expect(ruler, findsOneWidget);
      await shot(tester, 'marking-refused-small');
      await tester.tapAt(tester.getCenter(ruler));
      await settle(tester, 500);
      expect(find.bySemanticsLabel('10 out of 20'), findsOneWidget);
    });

    testWidgets('a mark can be taken back, and so can rubbing out', (
      tester,
    ) async {
      final school = await openApp(tester, Role.teacher, _reader);
      final (homework, _) = _handedIn(school, 1);
      await _open(tester, 'marking:${homework.id}');
      List<PenStroke> drawn() =>
          tester.widget<MarkingSheet>(find.byType(MarkingSheet)).strokes;
      final corner = tester.getTopLeft(find.byType(PenPad));
      await tester.tapAt(corner + const Offset(200, 60));
      await settle(tester, 300);
      await tester.tapAt(corner + const Offset(260, 120));
      await settle(tester, 300);
      expect(drawn(), hasLength(2));
      await tester.tap(roundButton('Undo'));
      await settle(tester, 300);
      expect(drawn(), hasLength(1));
      await tester.tap(roundButton('Rub everything out'));
      await settle(tester, 300);
      expect(drawn(), isEmpty);
      await tester.tap(roundButton('Undo'));
      await settle(tester, 300);
      expect(drawn(), hasLength(1));
    });

    testWidgets('the tools make way for the keyboard', (tester) async {
      final school = await openApp(tester, Role.teacher, _reader);
      final (homework, students) = _handedIn(school, 1);
      await _open(tester, 'marking:${homework.id}');
      final send = find.text('Return to ${students.single.firstName}');
      final comment = find.byType(TextField);
      await _tapInView(tester, comment);
      const keyboard = 336.0;
      tester.view.viewInsets = const FakeViewPadding(bottom: keyboard);
      await settle(tester, 900);
      expect(send.hitTestable(), findsNothing);
      await tester.enterText(comment, 'Now look up at sunset and say why.');
      await settle(tester, 500);
      expect(
        tester.getRect(comment).bottom,
        lessThan(Screens.phone.height - keyboard),
      );
      await shot(tester, 'marking-typing');
      tester.view.viewInsets = FakeViewPadding.zero;
      await settle(tester, 900);
      expect(send.hitTestable(), findsOneWidget);
      expect(find.text('Now look up at sunset and say why.'), findsOneWidget);
    });

    testWidgets('leaving half way asks first', (tester) async {
      final school = await openApp(tester, Role.teacher, _reader);
      final (homework, students) = _handedIn(school, 2);
      final name = students.first.firstName;
      await _open(tester, 'marking:${homework.id}');
      await tester.tapAt(
        tester.getTopLeft(find.byType(PenPad)) + const Offset(200, 60),
      );
      await settle(tester, 300);
      await tester.tap(roundButton('Close'));
      await settle(tester, 700);
      expect(find.text('Leave this page unmarked?'), findsOneWidget);
      await tester.tap(find.text('Keep marking'));
      await settle(tester, 700);
      expect(find.text('Return to $name'), findsOneWidget);
      await tester.tap(roundButton('Close'));
      await settle(tester, 700);
      await tester.tap(find.text('Leave'));
      await settle(tester, 900);
      expect(find.text('Return to $name'), findsNothing);
      expect(
        school.homework.submission(homework.id, students.first.id)!.state,
        SubmissionState.submitted,
      );
    });

    testWidgets('the last page ends the stack, and the next one can begin', (
      tester,
    ) async {
      final school = await openApp(tester, Role.teacher, _reader);
      final (homework, students) = _handedIn(school, 2);
      await _open(tester, 'marking:${homework.id}');
      for (final (i, s) in students.indexed) {
        await tester.tapAt(tester.getCenter(find.byType(ScoreRuler)));
        await settle(tester, 700);
        await tester.tap(find.text('Return to ${s.firstName}'));
        await tester.pump();
        await tester.pump();
        if (i == 0) {
          await settle(tester, 2000);
          continue;
        }
        for (var f = 0; f < 12; f++) {
          await shot(tester, 'last-${'$f'.padLeft(2, '0')}');
          await tester.pump(const Duration(milliseconds: 130));
        }
        await settle(tester, 1200);
        await shot(tester, 'last-end');
      }
      expect(find.text('Both marked'), findsOneWidget);
      expect(find.text('ALL MARKED'), findsOneWidget);
      expect(
        school.homework
            .toMark(Cast.okafor)
            .where((s) => s.homeworkId == homework.id),
        isEmpty,
      );
      final next = school.homework.toMark(Cast.okafor).first.homeworkId;
      final title = school.homework.byId(next).title;
      await tester.tap(find.textContaining(title));
      await settle(tester, 900);
      expect(find.byType(MarkingSheet), findsOneWidget);
      expect(find.textContaining('1 of '), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('on a tablet the page that turns is no wider than the paper', (
      tester,
    ) async {
      final school = await openApp(tester, Role.teacher, _tablet);
      final (homework, students) = _handedIn(school, 3);
      await _open(tester, 'marking:${homework.id}');
      await tester.tapAt(tester.getCenter(find.byType(ScoreRuler)));
      await settle(tester, 500);
      final head = tester.getRect(find.byType(SheetHead));
      await tester.tap(find.text('Return to ${students.first.firstName}'));
      await tester.pump();
      await tester.pump();
      final turn = tester.widget<PageTurn>(find.byType(PageTurn));
      expect(turn.from.topLeft, head.topLeft);
      expect(turn.from.width, head.width);
      for (var i = 0; i < 10; i++) {
        await shot(tester, 'tablet-turn-0$i');
        await tester.pump(PageTurn.duration ~/ 10);
      }
      await settle(tester, 700);
      expect(find.text('2 of 3'), findsOneWidget);
    });

    testWidgets('with motion off the next page is simply there', (
      tester,
    ) async {
      final school = await openApp(
        tester,
        Role.teacher,
        const Reader('calm', Screens.phone, calm: true),
      );
      final (homework, students) = _handedIn(school, 2);
      await _open(tester, 'marking:${homework.id}');
      await tester.tapAt(tester.getCenter(find.byType(ScoreRuler)));
      await tester.pump();
      await tester.tap(find.text('Return to ${students.first.firstName}'));
      await tester.pump();
      expect(find.byType(PageTurn), findsNothing);
      expect(find.text('2 of 2'), findsOneWidget);
    });

    testWidgets('nothing to mark says so', (tester) async {
      final school = await openApp(tester, Role.teacher, _reader);
      for (final s in school.homework.toMark(Cast.okafor)) {
        school.homework.returnWork(s.homeworkId, s.studentId, score: 8);
      }
      await _open(tester, 'marking');
      expect(find.text('All marked'), findsOneWidget);
      await shot(tester, 'tab-all-marked');
      await tester.tap(find.text('See what you have set'));
      await settle(tester, 900);
      expect(find.text('Set by you'), findsOneWidget);
    });
  });

  group('the store:', () {
    test('work is started once there are words or a photo', () {
      final store = demoSchool().homework;
      const id = 'hw-8b-math';
      expect(store.isStarted(id, Cast.maya), isFalse);
      store.saveDraft(id, Cast.maya, text: '   ');
      expect(store.isStarted(id, Cast.maya), isFalse);
      store.saveDraft(id, Cast.maya, text: 'Three to four');
      expect(store.isStarted(id, Cast.maya), isTrue);
      store.saveDraft(id, Cast.maya, text: '', photo: const WorkPhoto('abc'));
      expect(store.isStarted(id, Cast.maya), isTrue);
    });

    test('it knows when a class was last nudged about one homework', () {
      final (school, wait) = tickingSchool();
      final store = school.homework;
      expect(store.nudgedAt('hw-8b-lab'), isNull);
      store.nudge('hw-8b-lab');
      final first = school.clock.now;
      expect(store.nudgedAt('hw-8b-lab'), first);
      expect(store.nudgedAt('hw-8b-math'), isNull);
      wait(const Duration(hours: 2));
      store.nudge('hw-8b-lab');
      expect(store.nudgedAt('hw-8b-lab'), first.add(const Duration(hours: 2)));
    });
  });

  testWidgets('a teacher looks back at a page that has its marks', (
    tester,
  ) async {
    useScreen(tester, Screens.phone);
    await pumpPage(
      tester,
      demoSchool(),
      appPages.build(Feature.marking, 'hw-8b-web/stu-maya'),
      role: Role.teacher,
    );
    await settle(tester);
    expect(find.text('Maya Fernandes'), findsWidgets);
    expect(
      find.bySemanticsLabel(RegExp('Marked 18 out of 20')),
      findsOneWidget,
    );
    expect(find.textContaining('Return to'), findsNothing);
  });
}
