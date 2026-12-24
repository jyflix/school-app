import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/data.dart';
import 'meetings_parent.dart';
import 'meetings_teacher.dart';

/// Parent-teacher meetings, from whichever side of the table you sit.
class MeetingsPage extends StatelessWidget {
  const MeetingsPage({super.key});

  @override
  Widget build(BuildContext context) =>
      context.watch<SessionStore>().me is Guardian
      ? const ParentMeetings()
      : const TeacherMeetings();
}
