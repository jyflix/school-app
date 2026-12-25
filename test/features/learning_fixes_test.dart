import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/feature.dart';
import 'package:school_app/app/subject_tile.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/learning/card_face.dart';
import 'package:school_app/features/learning/card_stack.dart';
import 'package:school_app/features/learning/deck.dart';
import 'package:school_app/features/learning/focus_timer.dart';
import 'package:school_app/features/learning/learning.dart';
import 'package:school_app/features/learning/quiz_builder.dart';
import 'package:school_app/features/learning/quiz_paper.dart';
import 'package:school_app/features/learning/quiz_report.dart';
import 'package:school_app/features/learning/quizzes.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<void> tapText(WidgetTester tester, String text, [int ms = 900]) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.pump();
    await tester.tap(find.text(text).last);
    await settle(tester, ms);
  }

  group('focus', () {
    testWidgets('time that ran out yesterday counts for yesterday', (
      tester,
    ) async {
      useScreen(tester, Screens.phone);
      final (s, advance) = tickingSchool();
      await pumpPage(tester, s, learningPages[Feature.focus]!(null));
      await settle(tester, 1000);
      await tapText(tester, 'Start', 600);
      advance(const Duration(hours: 22));
      await settle(tester, 5000);
      expect(
        s.learning.focusFor(Cast.maya).first.finishedAt,
        tuesday.add(const Duration(minutes: 25)),
      );
      expect(find.text('minutes yesterday'), findsOneWidget);
      expect(s.learning.focusMinutes(Cast.maya, on: s.clock.today), 0);
    });

    test('time passes with the phone locked while the school rests', () {
      // In the evening the demo school shows a morning, and holds it still
      // while the app is out of sight.
      var phone = DateTime(2026, 3, 17, 20);
      final clock = SchoolClock(source: () => phone);
      final timer = FocusTimer(clock, const Duration(minutes: 25))..start();
      clock.rest();
      phone = phone.add(const Duration(minutes: 20));
      clock.wake();
      expect(timer.left, const Duration(minutes: 5));
      timer.pause();
      expect(timer.stoppedAt.isAfter(clock.now), isFalse);
    });
  });

  group('quizzes', () {
    for (final calm in [false, true]) {
      testWidgets('a double tap does one thing${calm ? ', calm' : ''}', (
        tester,
      ) async {
        useScreen(tester, const Size(375, 667));
        final s = demoSchool();
        await pumpPage(tester, s, const QuizPage('qz-cells'), calm: calm);
        await settle(tester);
        await tapText(tester, 'Start');
        await tapText(tester, 'Chloroplast');

        final next = tester.getCenter(find.text('Next'));
        await tester.tapAt(next);
        await tester.pump(const Duration(milliseconds: 150));
        await tester.tapAt(next);
        await settle(tester, 900);
        expect(find.text('2 of 6'), findsOneWidget);
        expect(find.text('Not this one'), findsNothing);
        expect(find.text('Right'), findsNothing);

        // The panel that comes up must not be tapped through either.
        final option = tester.getCenter(find.text('Hydrogen'));
        await tester.tapAt(option);
        await tester.pump(const Duration(milliseconds: 200));
        await tester.tapAt(option);
        await settle(tester, 900);
        expect(find.text('2 of 6'), findsOneWidget);
        expect(find.text('Not this one'), findsOneWidget);
      });
    }

    testWidgets('a new question takes the keyboard, not the title', (
      tester,
    ) async {
      useScreen(tester, Screens.phone);
      final s = demoSchool();
      await pumpPage(tester, s, const QuizBuilder(), role: Role.teacher);
      await settle(tester);
      await tester.enterText(find.byType(TextField).at(0), 'Food chains');
      await tester.enterText(
        find.byType(TextField).at(1),
        'What is a food web?',
      );
      await tester.pump();
      await tester.ensureVisible(find.bySemanticsLabel('Add a question'));
      await settle(tester, 300);
      await tester.tap(find.bySemanticsLabel('Add a question'));
      await settle(tester, 900);
      tester.testTextInput.enterText('What eats rabbits?');
      await tester.pump();
      expect(find.text('Food chains'), findsOneWidget);
      expect(find.text('What eats rabbits?').hitTestable(), findsOneWidget);
      await shot(tester, 'quiz-second');

      // Back to the first: the title must not take the keyboard again.
      await tester.tap(find.bySemanticsLabel('Question 1, not finished'));
      await settle(tester, 500);
      expect(tester.testTextInput.isVisible, isFalse);
    });

    testWidgets('one student is counted in whole students', (tester) async {
      useScreen(tester, Screens.phone);
      final s = demoSchool();
      final q = s.learning.createQuiz(
        title: 'New one',
        subjectId: 'science',
        classId: '8B',
        teacherId: Cast.okafor,
        questions: s.learning.quiz('qz-cells').questions,
      );
      s.learning.finishQuiz(q.id, Cast.maya, const [1, 2, 0, 0, 0, 0]);
      await pumpPage(tester, s, QuizReport(q), role: Role.teacher);
      await settle(tester);
      // Whole numbers are all a chart needs to count in whole steps.
      final chart = tester.widget<BarChart>(find.byType(BarChart));
      final counts = [for (final row in chart.series) ...row.values.nonNulls];
      expect(counts, everyElement(predicate<double>((v) => v % 1 == 0)));
      expect(counts.reduce((a, b) => a + b), 1);
      await shot(tester, 'quiz-report');
    });
  });

  testWidgets('a shuffle brings another card without changing a word', (
    tester,
  ) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool();
    await pumpPage(tester, s, const DeckPage('dk-cells'));
    await settle(tester);
    String top() =>
        tester.widget<CardStack>(find.byType(CardStack)).cards.first.card.front;
    final old = top();
    final middle = tester.getCenter(find.text(old));
    await tester.tap(roundButton('Shuffle'));
    await tester.pump();
    final fresh = top();
    expect(fresh, isNot(old));
    var last = middle.dx;
    for (var ms = 50; ms < 450; ms += 50) {
      await tester.pump(const Duration(milliseconds: 50));
      // The old card glides aside with its word, off the new one.
      final at = tester.getCenter(find.text(old).last).dx;
      expect(at, greaterThan(last));
      last = at;
      expect(tester.getCenter(find.text(fresh).first).dx, middle.dx);
    }
    await settle(tester, 700);
    expect(find.text(fresh).hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('every word on a subject colour can be read', (tester) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool();
    final quiz = s.learning.quiz('qz-cells');
    const card = FlashCard('Front', 'Back');
    for (final subject in DirectoryStore.subjects) {
      final fill = tileLook(subject.id).fill;
      final paper = Quiz(
        id: quiz.id,
        title: quiz.title,
        subjectId: subject.id,
        classId: quiz.classId,
        teacherId: quiz.teacherId,
        questions: quiz.questions,
        openedOn: quiz.openedOn,
      );
      await pumpPage(
        tester,
        s,
        Column(
          children: [
            SizedBox(height: 300, child: CardFace(card, subject.id)),
            QuizPaper(paper, detail: '', child: const SizedBox()),
          ],
        ),
      );
      for (final words in find.text(subject.name).evaluate()) {
        final ink = (words.widget as Text).style!.color!;
        expect(ink.a, 1, reason: subject.name);
        expect(contrast(ink, fill), greaterThan(4.5), reason: subject.name);
      }
      expect(find.text(subject.name), findsNWidgets(2));
    }
  });

  testWidgets('a half-written answer is still there on coming back', (
    tester,
  ) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool();
    final page = learningPages[Feature.questions]!('ask-1');
    await pumpPage(tester, s, page, role: Role.teacher);
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'Half an answer');
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    await pumpPage(tester, s, page, role: Role.teacher);
    await settle(tester);
    expect(find.text('Half an answer'), findsOneWidget);
    await tapText(tester, 'Send to Maya');
    expect(s.learning.doubt('ask-1')!.answer, 'Half an answer');
    expect(s.learning.answerDrafts, isEmpty);
  });

  testWidgets('an answered question can be opened and left', (tester) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool();
    final answered = s.learning
        .doubts(teacherId: Cast.okafor)
        .firstWhere((d) => d.isAnswered);
    await pumpPage(
      tester,
      s,
      learningPages[Feature.questions]!(answered.id),
      role: Role.teacher,
    );
    await settle(tester);
    expect(find.text(answered.answer!), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  for (final brightness in Brightness.values) {
    testWidgets('pictures ${brightness.name}', (tester) async {
      useScreen(tester, Screens.phone);
      final s = demoSchool();
      for (final f in [Feature.quizzes, Feature.flashcards, Feature.learn]) {
        await pumpPage(
          tester,
          s,
          learningPages[f]!(null),
          brightness: brightness,
        );
        await settle(tester);
        await shot(tester, '${brightness.name}-${f.name}');
      }
      expect(tester.takeException(), isNull);
    });
  }
}
