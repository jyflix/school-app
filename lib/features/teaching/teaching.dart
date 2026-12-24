import 'package:material_ui/material_ui.dart';

import '../../app/nav.dart';
import '../../app/today_frame.dart';
import '../../core/core.dart';

class TeacherToday extends StatelessWidget {
  const TeacherToday({super.key});

  @override
  Widget build(BuildContext context) => TodayFrame(
    momentAt: (minute) => bellMoment(context, minute),
    children: const [],
  );
}

/// Pages for this part of the app.
final teachingPages = <Feature, PageBuilder>{
  Feature.classes: (arg) => PageFrame(title: Feature.classes.title),
  Feature.register: (arg) => PageFrame(title: Feature.register.title),
  Feature.gradebook: (arg) => PageFrame(title: Feature.gradebook.title),
  Feature.merits: (arg) => PageFrame(title: Feature.merits.title),
  Feature.studentProfile: (arg) =>
      PageFrame(title: Feature.studentProfile.title),
};
