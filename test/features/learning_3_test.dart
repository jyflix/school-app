import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/feature.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/learning/card_face.dart';
import 'package:school_app/features/learning/card_stack.dart';
import 'package:school_app/features/learning/deck.dart';
import 'package:school_app/features/learning/learning.dart';
import 'package:school_app/features/learning/note_reader.dart';
import 'package:school_app/features/learning/quizzes.dart';
import 'package:school_app/features/learning/subject_page.dart';
import 'package:school_app/features/learning/suggestion.dart';

import '../support/harness.dart';

/// Flashcards, notes, and the Learn tab that ties them together.
void main() {
  setUpAll(loadAppFonts);

  Future<void> tapText(WidgetTester tester, String text, [int ms = 900]) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.pump();
    await tester.tap(find.text(text).last);
    await settle(tester, ms);
  }

  group('flashcards', () {
    /// The word on the card in the hand, whichever side is up.
    String top(WidgetTester tester) {
      final stack = tester.widget<CardStack>(find.byType(CardStack));
      return stack.cards.first.card.front;
    }

    Future<void> openDeck(
      WidgetTester tester,
      School s, {
      bool calm = false,
    }) async {
      useScreen(tester, Screens.phone);
      await pumpPage(tester, s, const DeckPage('dk-cells'), calm: calm);
      await settle(tester);
    }

    testWidgets('turn a card, flick it right, flick one left', (tester) async {
      final s = demoSchool();
      await openDeck(tester, s);
      final deck = s.learning.decks.firstWhere((d) => d.id == 'dk-cells');
      expect(top(tester), deck.cards[0].front);

      expect(find.text(deck.cards[0].back), findsNothing);
      await tester.tap(find.byType(CardStack));
      await settle(tester, 900);
      expect(find.text(deck.cards[0].back), findsOneWidget);
      expect(find.textContaining('Flick right if you know it'), findsOneWidget);

      await tester.drag(find.byType(CardStack), const Offset(180, 0));
      await tester.pump();
      // Saved the moment it is let go, with the next card already up.
      expect(s.learning.knownCards('dk-cells', Cast.maya), {0});
      expect(top(tester), deck.cards[1].front);
      await settle(tester, 900);
      expect(find.text('1'), findsOneWidget);

      await tester.drag(find.byType(CardStack), const Offset(-180, 0));
      await settle(tester, 900);
      expect(s.learning.knownCards('dk-cells', Cast.maya), {0});
      expect(top(tester), deck.cards[2].front);
      // Marked "Again", so it is back at the bottom of the stack.
      final stack = tester.widget<CardStack>(find.byType(CardStack));
      expect(stack.cards.last.card.front, deck.cards[1].front);
    });

    testWidgets('one stack flies back, even right after a new round', (
      tester,
    ) async {
      useScreen(tester, Screens.phone);
      final s = demoSchool();
      await pumpPage(tester, s, learningPages[Feature.flashcards]!(null));
      await tapText(tester, 'Parts of a cell');
      await tester.drag(find.byType(CardStack), const Offset(180, 0));
      await settle(tester, 900);
      await tester.tap(roundButton('Start over'));
      await settle(tester, 700);
      await tester.tap(find.text('Start over').last);
      await tester.pump();
      // The last round is still on its way out when the page is left.
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.byType(CardStack), findsNWidgets(2));
      // With the phone's own back button, which is never too early.
      await tester.binding.handlePopRoute();
      await settle(tester, 900);
      expect(tester.takeException(), isNull);
      expect(find.byType(CardStack), findsNothing);
    });

    testWidgets('a short drag springs back', (tester) async {
      final s = demoSchool();
      await openDeck(tester, s);
      final card = find.byWidgetPredicate(
        (w) => w is CardFace && w.card.front == 'Nucleus' && w.shade == 0,
      );
      final home = tester.getCenter(card);
      final finger = await tester.startGesture(home);
      for (var i = 0; i < 8; i++) {
        await finger.moveBy(const Offset(10, 0));
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(tester.getCenter(card).dx, greaterThan(home.dx + 50));
      expect(find.text('I know it'), findsNWidgets(2));
      await tester.pump(const Duration(milliseconds: 300));
      await finger.up();
      await settle(tester, 1500);
      expect(tester.getCenter(card).dx, moreOrLessEquals(home.dx, epsilon: .5));
      expect(s.learning.knownCards('dk-cells', Cast.maya), isEmpty);
      expect(top(tester), 'Nucleus');
    });

    testWidgets('a quick flick counts even when it is short', (tester) async {
      final s = demoSchool();
      await openDeck(tester, s);
      await tester.fling(find.byType(CardStack), const Offset(60, 0), 1400);
      await settle(tester, 900);
      expect(s.learning.knownCards('dk-cells', Cast.maya), {0});
    });

    testWidgets('buttons sort too, and cards marked "Again" come back', (
      tester,
    ) async {
      final s = demoSchool();
      await openDeck(tester, s);
      await tapText(tester, 'Again');
      await tapText(tester, 'Again');
      for (var i = 0; i < 6; i++) {
        await tapText(tester, 'I know it', 600);
      }
      // The two come back once, and one of them is still not known.
      expect(top(tester), 'Nucleus');
      await tapText(tester, 'I know it');
      await tapText(tester, 'Again', 1500);
      expect(find.text('You know 7 of 8 cards'), findsOneWidget);
      expect(find.text('Practise the last one'), findsOneWidget);
      await shot(tester, 'light-deck-left');

      // Straight on, while the end of the round is still fading.
      await tapText(tester, 'Practise the last one', 100);
      await settle(tester);
      expect(top(tester), 'Cell membrane');
      await tapText(tester, 'I know it', 1500);
      expect(find.text('You know all 8 cards'), findsOneWidget);
      expect(tester.widget<Confetti>(find.byType(Confetti)).burst, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shuffle and start over', (tester) async {
      final s = demoSchool();
      await openDeck(tester, s);
      List<String> order() => [
        for (final c in tester.widget<CardStack>(find.byType(CardStack)).cards)
          c.card.front,
      ];
      final before = order();
      await tester.tap(roundButton('Shuffle'));
      await settle(tester, 900);
      expect(order(), hasLength(8));
      expect(order().toSet(), before.toSet());

      // Nothing is known yet, so there is nothing to start over.
      expect(
        tester.widget<RoundButton>(roundButton('Start over')).onTap,
        isNull,
      );
      await tapText(tester, 'I know it');
      await tapText(tester, 'I know it');
      expect(s.learning.knownCards('dk-cells', Cast.maya), hasLength(2));
      await tester.tap(roundButton('Start over'));
      await settle(tester, 900);
      await tapText(tester, 'Start over', 1500);
      expect(s.learning.knownCards('dk-cells', Cast.maya), isEmpty);
      expect(order(), hasLength(8));
    });

    testWidgets('works without motion', (tester) async {
      final s = demoSchool();
      await openDeck(tester, s, calm: true);
      await tester.tap(find.byType(CardStack));
      await tester.pump();
      expect(find.text('Holds the DNA and controls the cell'), findsOneWidget);
      await tester.drag(find.byType(CardStack), const Offset(-180, 0));
      await tester.pump();
      await tester.tap(find.text('I know it'));
      await tester.pump();
      await tester.tap(roundButton('Shuffle'));
      await tester.pump();
      expect(s.learning.knownCards('dk-cells', Cast.maya), {1});
      expect(tester.takeException(), isNull);
    });

    testWidgets('a deck opens from the list and carries on from there', (
      tester,
    ) async {
      useScreen(tester, Screens.phone);
      final s = demoSchool();
      await pumpPage(tester, s, learningPages[Feature.flashcards]!(null));
      await settle(tester);
      await tester.tap(find.text('Start this deck'));
      await tester.pump();
      for (var i = 1; i <= 3; i++) {
        await tester.pump(const Duration(milliseconds: 90));
        await shot(tester, 'deck-open-$i');
      }
      await settle(tester);
      expect(find.byType(CardStack), findsOneWidget);
      await tapText(tester, 'I know it');
      await tester.tap(roundButton('Back'));
      await settle(tester);
      expect(find.text('1 known, 7 still to learn'), findsOneWidget);
      expect(find.text('Carry on'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('notes', () {
    testWidgets('reading to the end marks a note as read', (tester) async {
      useScreen(tester, Screens.phone);
      final s = demoSchool();
      await pumpPage(tester, s, learningPages[Feature.notes]!(null));
      await settle(tester);
      expect(find.text('8 of 8 still to read'), findsOneWidget);
      await tapText(tester, 'How plants make food', 2200);

      double line() =>
          tester.widget<ReadingLine>(find.byType(ReadingLine)).value;
      expect(line(), 0);
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -60));
      await settle(tester, 600);
      expect(line(), inExclusiveRange(0, 1));
      expect(s.learning.hasRead('nt-photo', Cast.maya), isFalse);

      await tester.drag(find.byType(Scrollable).last, const Offset(0, -900));
      await settle(tester, 900);
      expect(line(), 1);
      expect(s.learning.hasRead('nt-photo', Cast.maya), isTrue);
      expect(find.text('You have read this note'), findsOneWidget);
      await shot(tester, 'light-note-end');

      // What to do with it now.
      await tapText(tester, 'Parts of a cell', 2200);
      expect(find.byType(CardStack), findsOneWidget);
      await tester.tap(roundButton('Back'));
      await settle(tester);
      await tester.tap(roundButton('Back'));
      await settle(tester);
      expect(find.text('7 of 8 still to read'), findsOneWidget);
      expect(find.text('Read'), findsOneWidget);
      await shot(tester, 'light-notes-read');
    });

    testWidgets('a note that fits on the screen is marked by hand', (
      tester,
    ) async {
      useScreen(tester, const Size(390, 1600));
      final s = demoSchool();
      await pumpPage(tester, s, const NotePage('nt-photo'));
      await settle(tester);
      expect(s.learning.hasRead('nt-photo', Cast.maya), isFalse);
      await tapText(tester, 'I have read this');
      expect(s.learning.hasRead('nt-photo', Cast.maya), isTrue);
      expect(find.text('You have read this note'), findsOneWidget);

      // Turned on its side it no longer fits, and still counts as read.
      tester.view.physicalSize = const Size(844, 390);
      await settle(tester, 600);
      expect(tester.takeException(), isNull);
    });
  });

  group('learn', () {
    testWidgets('suggests a quiz, then a deck, then a note, then rest', (
      tester,
    ) async {
      final s = demoSchool();
      final me = s.directory.person(Cast.maya) as Student;
      Suggestion? next() => suggestFor(
        me,
        learning: s.learning,
        exams: s.exams,
        directory: s.directory,
        now: s.clock.now,
      );

      expect(next()!.id, 'qz-cells');
      for (final q in s.learning.quizzesFor(classId: '8B')) {
        s.learning.finishQuiz(q.id, me.id, [for (final _ in q.questions) 0]);
      }
      // The first exam is maths, on 30 March.
      expect(next()!.id, 'dk-percent');
      expect(next()!.why, '6 cards still to learn. Maths exam in 13 days.');
      for (final d in s.learning.decksFor(8)) {
        for (var i = 0; i < d.cards.length; i++) {
          s.learning.setKnown(d.id, me.id, i, known: true);
        }
      }
      expect(next()!.id, 'nt-ratio');
      for (final n in s.learning.notesFor(8)) {
        s.learning.markNoteRead(n.id, me.id);
      }
      expect(next(), isNull);

      // The page says so, and offers the timer instead.
      useScreen(tester, Screens.phone);
      await pumpPage(tester, s, learningPages[Feature.learn]!(null));
      await settle(tester);
      await shot(tester, 'light-learn-done');
      expect(find.text('All caught up'), findsOneWidget);
      expect(find.text('All done'), findsNWidgets(3));
      await tapText(tester, 'Start the focus timer');
      expect(find.text('25:00'), findsOneWidget);
    });

    testWidgets('one button opens what it suggests', (tester) async {
      useScreen(tester, Screens.phone);
      final s = demoSchool();
      await pumpPage(tester, s, learningPages[Feature.learn]!(null));
      await settle(tester);
      await tapText(tester, 'Try the quiz', 1500);
      expect(find.byType(QuizPage), findsOneWidget);
    });

    testWidgets('a subject has its road, cards, quizzes and notes', (
      tester,
    ) async {
      useScreen(tester, Screens.phone);
      final s = demoSchool();
      await pumpPage(tester, s, learningPages[Feature.learn]!(null));
      await settle(tester);
      await tapText(tester, 'Science', 1500);
      expect(find.byType(SubjectPage), findsOneWidget);
      expect(find.text('With Mr Okafor'), findsOneWidget);
      expect(find.text('Parts of a cell'), findsOneWidget);
      expect(find.text('Cells and energy'), findsOneWidget);
      expect(find.text('Respiration is not breathing'), findsOneWidget);
      await tapText(tester, 'Particles', 1500);
      expect(find.text('Science is on'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
