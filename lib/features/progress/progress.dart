import '../../app/nav.dart';
import 'attendance.dart';
import 'badges.dart';
import 'exams.dart';
import 'houses.dart';
import 'mood.dart';
import 'overview.dart';
import 'planner.dart';
import 'report_card.dart';

/// Pages for this part of the app.
final progressPages = <Feature, PageBuilder>{
  Feature.progress: (arg) => const ProgressPage(),
  Feature.reportCard: (arg) => ReportCardPage(examId: arg),
  Feature.exams: (arg) => const ExamsPage(),
  Feature.attendance: (arg) => AttendancePage(studentId: arg),
  Feature.achievements: (arg) => BadgesPage(studentId: arg),
  Feature.houses: (arg) => const HousesPage(),
  Feature.mood: (arg) => const MoodPage(),
  Feature.planner: (arg) => const PlannerPage(),
};
