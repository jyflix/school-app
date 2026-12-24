import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/feature.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/learning/learning.dart';
import 'package:school_app/features/learning/quiz_run.dart';
import 'package:school_app/features/learning/quizzes.dart';
import 'package:school_app/features/learning/time_ring.dart';

import '../support/harness.dart';

/// Quizzes: taking one, reading the results, and writing one.
void main() {
  setUpAll(loadAppFonts);

  Future<void> tapText(WidgetTester tester, String text, [int ms = 900]) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.pump();
    await tester.tap(find.text(text).last);
    await settle(tester, ms);
  }

  Future<void> openCells(
    WidgetTester tester,
    School s, {
    bool calm = false,
  }) async {
    useScreen(tester, Screens.phone);
    await pumpPage(tester, s, const QuizPage('qz-cells'), calm: calm);
    await settle(tester);
    await tapText(tester, 'Start');
  }

  testWidgets('right, wrong and late answers are saved once', (tester) async {
    final s = demoSchool();
    await openCells(tester, s);
    final quiz = s.learning.quiz('qz-cells');

    await tapText(tester, 'Chloroplast');
    expect(find.text('Right'), findsOneWidget);
    expect(find.text(quiz.questions[0].why), findsOneWidget);

    await tapText(tester, 'Next');
    await tapText(tester, 'Oxygen');
    expect(find.text('Not this one'), findsOneWidget);

    // Nothing is chosen for the third, so its time runs out.
    await tapText(tester, 'Next');
    await settle(tester, 31000);
    expect(find.text('The time ran out'), findsOneWidget);
    expect(find.text('0 s'), findsOneWidget);

    await tapText(tester, 'Next');
    for (final right in ['Controls what goes in and out', 'Cell wall']) {
      await tapText(tester, right);
      await tapText(tester, 'Next');
    }
    await tapText(tester, 'Oxygen');
    expect(s.learning.bestAttempt(quiz.id, Cast.maya), isNull);
    await tapText(tester, 'See how you did', 3500);

    final saved = s.learning
        .attemptsFor(quiz.id)
        .singleWhere((a) => a.studentId == Cast.maya);
    final oxygen = quiz.questions[1].options.indexOf('Oxygen');
    expect(saved.studentId, Cast.maya);
    expect(saved.answers, [1, oxygen, -1, 1, 0, 1]);
    expect(saved.correct, 4);
    expect(find.text('of 6 right'), findsOneWidget);
    expect(
      find.textContaining('The time ran out on 1 question'),
      findsOneWidget,
    );
    expect(find.text('You said: Oxygen'), findsOneWidget);

    await tapText(tester, 'Done');
    expect(find.text('Your best so far'), findsOneWidget);
    final mine = s.learning
        .attemptsFor(quiz.id)
        .where((a) => a.studentId == Cast.maya);
    expect(mine, hasLength(1));
  });

  testWidgets('an answer locks, and the clock waits for "Next"', (
    tester,
  ) async {
    final s = demoSchool();
    await openCells(tester, s);
    await tapText(tester, 'Vacuole');
    final left = tester.widget<TimeRing>(find.byType(TimeRing)).time.value;
    // A second choice changes nothing, however long it takes.
    await tester.tap(find.text('Chloroplast'), warnIfMissed: false);
    await settle(tester, 40000);
    expect(find.text('Not this one'), findsOneWidget);
    expect(find.text('1 of 6'), findsOneWidget);
    expect(tester.widget<TimeRing>(find.byType(TimeRing)).time.value, left);
  });

  testWidgets('leaving asks first and stops the clock', (tester) async {
    final s = demoSchool();
    await openCells(tester, s);
    await tester.tap(roundButton('Leave the quiz'));
    await settle(tester, 40000);
    expect(find.text('Leave this quiz?'), findsOneWidget);
    await tapText(tester, 'Keep going');
    expect(find.text('The time ran out'), findsNothing);
    expect(find.text('1 of 6'), findsOneWidget);

    await tester.tap(roundButton('Leave the quiz'));
    await settle(tester, 900);
    await tapText(tester, 'Leave');
    expect(find.text('Not tried yet'), findsOneWidget);
    expect(s.learning.bestAttempt('qz-cells', Cast.maya), isNull);
  });

  testWidgets('without motion the countdown still counts and still ends', (
    tester,
  ) async {
    final s = demoSchool();
    await openCells(tester, s, calm: true);
    expect(find.text('30 s'), findsOneWidget);
    await settle(tester, 10000);
    expect(find.text('20 s'), findsOneWidget);
    await settle(tester, 20000);
    expect(find.text('The time ran out'), findsOneWidget);
  });

  testWidgets('the countdown keeps time when the phone turns animations off', (
    tester,
  ) async {
    // Unlike the `calm` flag, this makes Flutter shorten every animation.
    final flags = tester.platformDispatcher
      ..accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
    addTearDown(flags.clearAccessibilityFeaturesTestValue);
    final s = demoSchool();
    await openCells(tester, s, calm: true);
    await settle(tester, 20000);
    expect(find.text('The time ran out'), findsNothing);
    await settle(tester, 10000);
    expect(find.text('The time ran out'), findsOneWidget);
  });

  testWidgets('full marks, then trying again', (tester) async {
    final s = demoSchool();
    await openCells(tester, s);
    final quiz = s.learning.quiz('qz-cells');
    for (final (i, q) in quiz.questions.indexed) {
      await tapText(tester, q.options[q.answer]);
      await tapText(tester, i == 5 ? 'See how you did' : 'Next', 600);
    }
    await settle(tester, 2500);
    expect(find.text('Full marks. Every one of them right.'), findsOneWidget);
    expect(tester.widget<Confetti>(find.byType(Confetti)).burst, 1);

    // Straight back in, while the old page is still fading.
    await tapText(tester, 'Try again', 100);
    await settle(tester);
    expect(find.text('1 of 6'), findsOneWidget);
    for (final (i, q) in quiz.questions.indexed) {
      await tapText(tester, q.options[(q.answer + 1) % q.options.length]);
      await tapText(tester, i == 5 ? 'See how you did' : 'Next', 600);
    }
    await settle(tester, 2500);
    expect(find.text('Your best is still 6.'), findsOneWidget);
    expect(tester.widget<Confetti>(find.byType(Confetti)).burst, 0);
    expect(
      s.learning.attemptsFor(quiz.id).where((a) => a.studentId == Cast.maya),
      hasLength(2),
    );
    expect(s.learning.bestAttempt(quiz.id, Cast.maya)!.correct, 6);
  });

  testWidgets('a student looks back on an earlier try', (tester) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool();
    await pumpPage(tester, s, learningPages[Feature.quizzes]!('qz-ratio'));
    await settle(tester);
    expect(find.text('Your best so far'), findsOneWidget);
    await tapText(tester, '4 of 6 right');
    expect(find.textContaining('Ratio and percent, '), findsOneWidget);
    expect(find.textContaining('Right answer: '), findsNWidgets(2));
  });

  testWidgets('a quiz for another class does not open', (tester) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool();
    await pumpPage(tester, s, const QuizPage('qz-5frac'));
    await settle(tester);
    expect(find.text('This quiz is not here any more'), findsOneWidget);
  });

  testWidgets('a teacher sees scores and the hardest question', (tester) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool()..session.signInAs(Cast.costa);
    await pumpPage(tester, s, learningPages[Feature.quizzes]!(null));
    await settle(tester);
    final rivers = s.learning.attemptsFor('qz-rivers');
    final average = rivers.fold(0, (sum, a) => sum + a.correct) / rivers.length;
    expect(find.text(average.toStringAsFixed(1)), findsOneWidget);
    expect(find.text('${rivers.length} of 20 have tried it'), findsOneWidget);
    await shot(tester, 'light-teacher-quizzes-costa');

    await tapText(tester, 'Rivers, source to sea', 2200);
    expect(find.text('of 5 on average'), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);
    final questions = s.learning.quiz('qz-rivers').questions;
    final right = [
      for (final (i, q) in questions.indexed)
        rivers.where((a) => a.answers[i] == q.answer).length,
    ];
    final fewest = right.reduce((a, b) => a < b ? a : b);
    expect(
      find.text('$fewest of ${rivers.length} got it right'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a teacher trying their own quiz saves nothing', (tester) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool();
    await pumpPage(tester, s, const QuizPage('qz-cells'), role: Role.teacher);
    await settle(tester);
    await tapText(tester, 'Try it yourself');
    expect(find.byType(QuizRun), findsOneWidget);
    final quiz = s.learning.quiz('qz-cells');
    final before = s.learning.attemptsFor(quiz.id);
    for (final (i, q) in quiz.questions.indexed) {
      await tapText(tester, q.options[q.answer], 600);
      await tapText(tester, i == 5 ? 'See how you did' : 'Next', 600);
    }
    await settle(tester);
    expect(find.text('of 6 right'), findsOneWidget);
    expect(s.learning.attemptsFor(quiz.id), before);
  });

  testWidgets('a teacher writes a quiz and the class sees it', (tester) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool();
    await pumpPage(
      tester,
      s,
      learningPages[Feature.quizzes]!(null),
      role: Role.teacher,
    );
    await settle(tester);
    final before = s.learning.quizzesFor().length;
    await tapText(tester, 'New quiz');

    // Nothing written yet: it says what is missing and stays here.
    await tapText(tester, 'Give to a class');
    expect(find.text('The quiz needs a title'), findsOneWidget);
    expect(find.text('Give the quiz a title').hitTestable(), findsOneWidget);
    expect(s.learning.quizzesFor(), hasLength(before));

    Finder field(String hint) => find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.hintText == hint,
    );
    Future<void> write(String hint, String text) async {
      await tester.ensureVisible(field(hint));
      await tester.enterText(field(hint), text);
      await settle(tester, 300);
    }

    await write('Photosynthesis check', 'States of matter');
    await tapText(tester, 'Grade 8B');
    await write('What gas do leaves take in?', 'What is steam?');
    await write('Answer A', 'A liquid');
    await write('Answer B', 'A gas');
    await shot(tester, 'light-teacher-builder-filling');
    await tapText(tester, 'Give to Grade 8B');
    expect(find.text('Question 1 has no right answer marked'), findsOneWidget);
    await shot(tester, 'light-teacher-builder-refused');
    expect(s.learning.quizzesFor(), hasLength(before));

    Future<void> press(String label) async {
      final target = find.bySemanticsLabel(label);
      await tester.ensureVisible(target);
      await tester.pump();
      await tester.tap(target);
      await settle(tester, 700);
    }

    await press('Answer B is right');
    await press('Add a question');
    await write('What gas do leaves take in?', 'What is ice?');
    await write('Answer A', 'A solid');
    await tapText(tester, 'Give to Grade 8B');
    expect(
      find.text('Question 2 needs all its answers filled in'),
      findsOneWidget,
    );
    await write('Answer B', 'a solid');
    await press('Answer A is right');
    expect(
      find.text('Question 2 has two answers that are the same'),
      findsOneWidget,
    );
    await write('Answer B', 'A gas');
    await tapText(tester, 'Give to Grade 8B', 2200);

    expect(s.learning.quizzesFor(), hasLength(before + 1));
    final made = s.learning.quizzesFor(classId: '8B').first;
    expect(made.title, 'States of matter');
    expect(made.subjectId, 'science');
    expect([for (final q in made.questions) q.answer], [1, 0]);
    expect(find.text('Grade 8B can try it now'), findsOneWidget);
    expect(find.text('States of matter'), findsOneWidget);

    // The class.
    await tester.pumpWidget(const SizedBox());
    s.session.signInAs(Cast.maya);
    expect(s.inbox.forPerson(Cast.maya).first.link, 'quizzes:${made.id}');
    await pumpPage(tester, s, QuizPage(made.id));
    await settle(tester);
    expect(find.text('Not tried yet'), findsOneWidget);
    await tapText(tester, 'Start');
    await tapText(tester, 'A gas');
    expect(find.text('Right'), findsOneWidget);
  });

  testWidgets('a half-written quiz is not thrown away by accident', (
    tester,
  ) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool();
    await pumpPage(
      tester,
      s,
      learningPages[Feature.quizzes]!(null),
      role: Role.teacher,
    );
    await settle(tester);
    await tapText(tester, 'New quiz');
    await tester.enterText(find.byType(TextField).first, 'Unfinished');
    await settle(tester, 300);
    await tester.tap(roundButton('Back'));
    await settle(tester, 900);
    expect(find.text('Leave without finishing?'), findsOneWidget);
    await tapText(tester, 'Keep writing');
    expect(find.text('Unfinished'), findsOneWidget);
    await tester.tap(roundButton('Back'));
    await settle(tester, 900);
    await tapText(tester, 'Throw it away');
    expect(find.text('Cells and energy'), findsOneWidget);
  });
}
