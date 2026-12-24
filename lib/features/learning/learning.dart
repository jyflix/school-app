import '../../app/nav.dart';
import '../../core/core.dart';

/// Pages for this part of the app.
final learningPages = <Feature, PageBuilder>{
  Feature.learn: (arg) => PageFrame(title: Feature.learn.title),
  Feature.quizzes: (arg) => PageFrame(title: Feature.quizzes.title),
  Feature.flashcards: (arg) => PageFrame(title: Feature.flashcards.title),
  Feature.notes: (arg) => PageFrame(title: Feature.notes.title),
  Feature.syllabus: (arg) => PageFrame(title: Feature.syllabus.title),
  Feature.focus: (arg) => PageFrame(title: Feature.focus.title),
  Feature.questions: (arg) => PageFrame(title: Feature.questions.title),
};
