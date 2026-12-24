import '../../app/nav.dart';
import 'deck.dart';
import 'flashcards.dart';
import 'focus.dart';
import 'learn.dart';
import 'note_reader.dart';
import 'notes.dart';
import 'question_page.dart';
import 'questions.dart';
import 'quizzes.dart';
import 'syllabus.dart';

/// Pages for this part of the app.
final learningPages = <Feature, PageBuilder>{
  Feature.learn: (_) => const LearnPage(),
  Feature.quizzes: (id) => id == null ? const QuizzesPage() : QuizPage(id),
  Feature.flashcards: (id) =>
      id == null ? const FlashcardsPage() : DeckPage(id),
  Feature.notes: (id) => id == null ? const NotesPage() : NotePage(id),
  Feature.syllabus: (subjectId) => SyllabusPage(subjectId: subjectId),
  Feature.focus: (_) => const FocusPage(),
  Feature.questions: (id) =>
      id == null ? const QuestionsPage() : QuestionPage(id),
};
