import 'package:material_ui/material_ui.dart';

import '../../app/nav.dart';
import '../../app/today_frame.dart';
import '../../core/core.dart';

class AdminToday extends StatelessWidget {
  const AdminToday({super.key});

  @override
  Widget build(BuildContext context) => TodayFrame(
    momentAt: (minute) => bellMoment(context, minute),
    children: const [],
  );
}

/// Pages for this part of the app.
final adminPages = <Feature, PageBuilder>{
  Feature.people: (arg) => PageFrame(title: Feature.people.title),
  Feature.insights: (arg) => PageFrame(title: Feature.insights.title),
  Feature.admissions: (arg) => PageFrame(title: Feature.admissions.title),
  Feature.timetable: (arg) => PageFrame(title: Feature.timetable.title),
  Feature.cover: (arg) => PageFrame(title: Feature.cover.title),
  Feature.school: (arg) => PageFrame(title: Feature.school.title),
};
