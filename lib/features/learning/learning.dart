import '../../app/nav.dart';
import 'flashcards.dart';
import 'focus.dart';
import 'learn.dart';
import 'notes.dart';
import 'question_page.dart';
import 'questions.dart';
import 'quizzes.dart';
import 'syllabus.dart';

/// Pages for this part of the app.
final learningPages = <Feature, PageBuilder>{
  Feature.learn: (_) => const LearnPage(),
  Feature.quizzes: (id) => id == null ? const QuizzesPage() : QuizPage(id),
  Feature.flashcards: (_) => const FlashcardsPage(),
  Feature.notes: (_) => const NotesPage(),
  Feature.syllabus: (_) => const SyllabusPage(),
  Feature.focus: (_) => const FocusPage(),
  Feature.questions: (id) =>
      id == null ? const QuestionsPage() : QuestionPage(id),
};
