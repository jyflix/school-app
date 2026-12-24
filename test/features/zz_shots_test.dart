import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/feature.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/learning/ask.dart';
import 'package:school_app/features/learning/deck.dart';
import 'package:school_app/features/learning/learning.dart';
import 'package:school_app/features/learning/note_reader.dart';
import 'package:school_app/features/learning/quiz_builder.dart';
import 'package:school_app/features/learning/quiz_run.dart';
import 'package:school_app/features/learning/subject_page.dart';

import '../support/harness.dart';

Widget _page(Feature f, [String? arg]) => learningPages[f]!(arg);

void main() {
  setUpAll(loadAppFonts);

  for (final dark in [false, true]) {
    final b = dark ? Brightness.dark : Brightness.light;
    final k = dark ? 'd' : 'l';
    testWidgets('tall $k', (tester) async {
      for (final (name, h, role, page) in [
        ('learn', 1760.0, Role.student, _page(Feature.learn)),
        ('syllabus', 1500.0, Role.student, _page(Feature.syllabus)),
        ('note', 1500.0, Role.student, const NotePage('nt-photo')),
        ('flash', 1100.0, Role.student, _page(Feature.flashcards)),
        ('notes', 1500.0, Role.student, _page(Feature.notes)),
        ('builder', 1500.0, Role.teacher, const QuizBuilder()),
        ('subject', 1200.0, Role.student, const SubjectPage('geography')),
      ]) {
        useScreen(tester, Size(390, h));
        final s = demoSchool();
        await pumpPage(tester, s, page, role: role, brightness: b);
        await settle(tester);
        await shot(tester, 'tall-$k-$name');
        await tester.pumpWidget(const SizedBox());
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('quiz frames', (tester) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool();
    await pumpPage(tester, s, _page(Feature.quizzes, 'qz-cells'));
    await settle(tester);
    await tester.tap(find.text('Start'));
    await settle(tester, 160);
    await tester.pump(const Duration(milliseconds: 200));
    await shot(tester, 'quiz-1');
    await tester.pump(const Duration(milliseconds: 180));
    await shot(tester, 'quiz-2');
    await settle(tester, 1500);
    await tester.tap(find.text('Chloroplast'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 180));
    await shot(tester, 'quiz-3');
    await settle(tester, 1000);
    await shot(tester, 'quiz-4');
    await tester.tap(find.text('Next'));
    await settle(tester, 1500);
    await tester.tap(find.text('Oxygen'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await shot(tester, 'quiz-5');
    await settle(tester, 1000);
    await shot(tester, 'quiz-6');
    await tester.tap(find.text('Next'));
    await settle(tester, 27000);
    await shot(tester, 'quiz-7');
    await settle(tester, 4500);
    await shot(tester, 'quiz-8');
    for (final a in [
      'Next',
      'Controls what goes in and out',
      'Next',
      'Cell wall',
      'Next',
      'Oxygen',
    ]) {
      await tester.tap(find.text(a));
      await settle(tester, 1200);
    }
    await shot(tester, 'quiz-9');
    await tester.tap(find.text('See how you did'));
    await settle(tester, 700);
    await shot(tester, 'quiz-10');
    await settle(tester, 2500);
    await shot(tester, 'quiz-11');
    expect(tester.takeException(), isNull);
  });

  testWidgets('card frames', (tester) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool();
    await pumpPage(tester, s, const DeckPage('dk-cells'));
    await settle(tester);
    await tester.tap(find.text('Nucleus'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await shot(tester, 'card-1');
    await settle(tester, 900);
    await shot(tester, 'card-2');
    final g = await tester.startGesture(const Offset(200, 330));
    for (var i = 0; i < 10; i++) {
      await g.moveBy(const Offset(7, -2));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await shot(tester, 'card-3');
    for (var i = 0; i < 10; i++) {
      await g.moveBy(const Offset(8, -2));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(milliseconds: 200));
    await shot(tester, 'card-4');
    await g.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    await shot(tester, 'card-5');
    await settle(tester, 900);
    await shot(tester, 'card-6');
    await tester.tap(find.text('Again'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 230));
    await shot(tester, 'card-7');
    await settle(tester, 900);
    for (var i = 0; i < 7; i++) {
      await tester.tap(find.text('I know it').last);
      await settle(tester, 700);
    }
    await shot(tester, 'card-8');
    expect(tester.takeException(), isNull);
  });

  testWidgets('road frames', (tester) async {
    useScreen(tester, const Size(390, 1250));
    final s = demoSchool();
    await pumpPage(tester, s, _page(Feature.syllabus));
    for (var i = 1; i <= 5; i++) {
      await settle(tester, 320);
      await shot(tester, 'road-$i');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('focus frames', (tester) async {
    for (final dark in [false, true]) {
      useScreen(tester, Screens.phone);
      final (s, advance) = tickingSchool();
      await pumpPage(
        tester,
        s,
        _page(Feature.focus),
        brightness: dark ? Brightness.dark : Brightness.light,
      );
      final k = dark ? 'd' : 'l';
      await settle(tester);
      await tester.tap(find.text('Maths'));
      await settle(tester, 400);
      await tester.tap(find.text('Start'));
      await settle(tester, 600);
      await shot(tester, 'focus-$k-1');
      for (final (i, m) in [10, 8, 4, 2].indexed) {
        advance(Duration(minutes: m));
        await settle(tester, 300);
        await shot(tester, 'focus-$k-${i + 2}');
      }
      advance(const Duration(minutes: 1));
      await settle(tester, 1200);
      await shot(tester, 'focus-$k-6');
      await settle(tester, 4500);
      await shot(tester, 'focus-$k-7');
      await tester.pumpWidget(const SizedBox());
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('ask', (tester) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool();
    await pumpPage(tester, s, const AskPage());
    await settle(tester);
    await tester.tap(find.text('Ask'));
    await settle(tester);
    await shot(tester, 'ask-1');
    await tester.tap(find.text('Science'));
    await tester.enterText(
      find.byType(TextField),
      'Why is ice lighter than water?',
    );
    await settle(tester);
    await shot(tester, 'ask-2');
    expect(tester.takeException(), isNull);
  });

  testWidgets('report', (tester) async {
    for (final h in [844.0, 1500.0]) {
      useScreen(tester, Size(390, h));
      final s = demoSchool();
      s.session.signInAs(Cast.costa);
      await pumpPage(tester, s, _page(Feature.quizzes, 'qz-rivers'));
      await settle(tester);
      await shot(tester, 'report-${h.round()}');
      await tester.pumpWidget(const SizedBox());
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('run small', (tester) async {
    useScreen(tester, Screens.small);
    final s = demoSchool();
    await pumpPage(
      tester,
      s,
      QuizRun(s.learning.quiz('qz-cells')),
      textScale: 1.6,
    );
    await settle(tester);
    await tester.ensureVisible(find.text('Nucleus'));
    await settle(tester, 400);
    await tester.tap(find.text('Nucleus'));
    await settle(tester, 1500);
    await shot(tester, 'run-small');
    expect(tester.takeException(), isNull);
  });

  testWidgets('odd sizes', (tester) async {
    for (final (k, size) in [
      ('tab', Screens.tablet),
      ('land', const Size(844, 390)),
      ('big', Screens.large),
    ]) {
      for (final (name, role, page) in [
        ('learn', Role.student, _page(Feature.learn)),
        ('syllabus', Role.student, _page(Feature.syllabus)),
        ('focus', Role.student, _page(Feature.focus)),
        ('deck', Role.student, const DeckPage('dk-cells')),
        ('flash', Role.student, _page(Feature.flashcards)),
        ('quiz', Role.student, _page(Feature.quizzes, 'qz-cells')),
        ('builder', Role.teacher, const QuizBuilder()),
      ]) {
        useScreen(
          tester,
          size,
          top: k == 'land' ? 0 : 47,
          bottom: k == 'land' ? 21 : 34,
        );
        final s = demoSchool();
        await pumpPage(tester, s, page, role: role);
        await settle(tester);
        if (name == 'quiz') {
          await tester.tap(find.text('Start'));
          await settle(tester);
          await tester.tap(
            find.text('Nucleus').hitTestable(),
            warnIfMissed: false,
          );
          await settle(tester);
        }
        if (name == 'focus') {
          await tester.ensureVisible(find.text('Start'));
          await tester.pump();
          await tester.tap(find.text('Start'));
          await settle(tester);
        }
        await shot(tester, '$k-$name');
        final e = tester.takeException();
        if (e != null) debugPrint('$k $name: $e');
        await tester.pumpWidget(const SizedBox());
      }
    }
  });
}
