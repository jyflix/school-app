import 'package:material_ui/material_ui.dart';

import '../../app/nav.dart';
import '../../app/today_frame.dart';
import '../../core/core.dart';

class ParentToday extends StatelessWidget {
  const ParentToday({super.key});

  @override
  Widget build(BuildContext context) => TodayFrame(
    momentAt: (minute) => bellMoment(context, minute),
    children: const [],
  );
}

/// Pages for this part of the app.
final familyPages = <Feature, PageBuilder>{
  Feature.child: (arg) => PageFrame(title: Feature.child.title),
  Feature.gatePass: (arg) => PageFrame(title: Feature.gatePass.title),
  Feature.meetings: (arg) => PageFrame(title: Feature.meetings.title),
  Feature.consents: (arg) => PageFrame(title: Feature.consents.title),
  Feature.health: (arg) => PageFrame(title: Feature.health.title),
  Feature.leave: (arg) => PageFrame(title: Feature.leave.title),
  Feature.approvals: (arg) => PageFrame(title: Feature.approvals.title),
};
