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

/// Every page of this area, for every role that can open it.
final _pages = <String, (Role, Widget Function(School))>{
  'learn': (Role.student, (_) => _page(Feature.learn)),
  'subject': (Role.student, (_) => const SubjectPage('science')),
  'quizzes': (Role.student, (_) => _page(Feature.quizzes)),
  'quiz-start': (Role.student, (_) => _page(Feature.quizzes, 'qz-cells')),
  'quiz-best': (Role.student, (_) => _page(Feature.quizzes, 'qz-ratio')),
  'quiz-gone': (Role.student, (_) => _page(Feature.quizzes, 'nope')),
  'quiz-run': (Role.student, (s) => QuizRun(s.learning.quiz('qz-cells'))),
  'flashcards': (Role.student, (_) => _page(Feature.flashcards)),
  'deck': (Role.student, (_) => const DeckPage('dk-cells')),
  'deck-gone': (Role.student, (_) => const DeckPage('nope')),
  'notes': (Role.student, (_) => _page(Feature.notes)),
  'note': (Role.student, (_) => const NotePage('nt-photo')),
  'note-gone': (Role.student, (_) => const NotePage('nope')),
  'syllabus': (Role.student, (_) => _page(Feature.syllabus)),
  'syllabus-parent': (Role.parent, (_) => _page(Feature.syllabus)),
  'syllabus-teacher': (Role.teacher, (_) => _page(Feature.syllabus)),
  'focus': (Role.student, (_) => _page(Feature.focus)),
  'questions': (Role.student, (_) => _page(Feature.questions)),
  'question-answered': (Role.student, (_) => _page(Feature.questions, 'ask-2')),
  'question-waiting': (Role.student, (_) => _page(Feature.questions, 'ask-1')),
  'question-gone': (Role.student, (_) => _page(Feature.questions, 'nope')),
  'ask': (Role.student, (_) => const AskPage()),
  'teacher-quizzes': (Role.teacher, (_) => _page(Feature.quizzes)),
  'teacher-quiz': (Role.teacher, (_) => _page(Feature.quizzes, 'qz-cells')),
  'teacher-quiz-gone': (Role.teacher, (_) => _page(Feature.quizzes, 'nope')),
  'teacher-builder': (Role.teacher, (_) => const QuizBuilder()),
  'teacher-questions': (Role.teacher, (_) => _page(Feature.questions)),
  'teacher-question': (Role.teacher, (_) => _page(Feature.questions, 'ask-4')),
};

/// The class average and the hardest question need a quiz people have tried.
School _school() => demoSchool();

void main() {
  setUpAll(loadAppFonts);

  group('opens on a phone:', () {
    for (final MapEntry(key: name, value: (role, build)) in _pages.entries) {
      testWidgets(name, (tester) async {
        useScreen(tester, Screens.phone);
        final s = _school();
        await pumpPage(tester, s, build(s), role: role);
        await settle(tester);
        await shot(tester, 'light-$name');
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('small, large text, dark:', () {
    for (final MapEntry(key: name, value: (role, build)) in _pages.entries) {
      testWidgets(name, (tester) async {
        useScreen(tester, Screens.small);
        final s = _school();
        await pumpPage(
          tester,
          s,
          build(s),
          role: role,
          brightness: Brightness.dark,
          textScale: 1.6,
        );
        await settle(tester);
        await shot(tester, 'small-$name');
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('without motion:', () {
    for (final MapEntry(key: name, value: (role, build)) in _pages.entries) {
      testWidgets(name, (tester) async {
        useScreen(tester, Screens.phone);
        final s = _school();
        await pumpPage(
          tester,
          s,
          build(s),
          role: role,
          brightness: Brightness.dark,
          calm: true,
        );
        // Nothing may still be on its way in after a frame or two.
        await settle(tester, 200);
        await shot(tester, 'calm-$name');
        expect(tester.takeException(), isNull);
      });
    }
  });
}
