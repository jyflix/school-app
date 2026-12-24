import '../../app/nav.dart';
import '../../core/core.dart';

/// Pages for this part of the app.
final progressPages = <Feature, PageBuilder>{
  Feature.progress: (arg) => PageFrame(title: Feature.progress.title),
  Feature.reportCard: (arg) => PageFrame(title: Feature.reportCard.title),
  Feature.exams: (arg) => PageFrame(title: Feature.exams.title),
  Feature.attendance: (arg) => PageFrame(title: Feature.attendance.title),
  Feature.achievements: (arg) => PageFrame(title: Feature.achievements.title),
  Feature.houses: (arg) => PageFrame(title: Feature.houses.title),
  Feature.mood: (arg) => PageFrame(title: Feature.mood.title),
  Feature.planner: (arg) => PageFrame(title: Feature.planner.title),
};
