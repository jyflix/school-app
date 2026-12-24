import '../../app/nav.dart';
import 'admissions.dart';
import 'applicant_page.dart';
import 'cover.dart';
import 'insights.dart';
import 'people.dart';
import 'person_page.dart';
import 'school.dart';
import 'timetable.dart';

export 'today.dart' show AdminToday;

/// Pages for this part of the app.
final adminPages = <Feature, PageBuilder>{
  Feature.people: (arg) => arg == null ? const PeoplePage() : PersonPage(arg),
  Feature.insights: (_) => const InsightsPage(),
  Feature.admissions: (arg) =>
      arg == null ? const AdmissionsPage() : ApplicantPage(arg),
  Feature.timetable: (arg) => TimetablePage(arg: arg),
  Feature.cover: (_) => const CoverPage(),
  Feature.school: (arg) => SchoolPage(arg: arg),
};
