import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/data.dart';
import 'meetings_parent.dart';
import 'meetings_teacher.dart';

/// Parent-teacher meetings, from whichever side of the table you sit.
class MeetingsPage extends StatefulWidget {
  const MeetingsPage({super.key, this.childId});

  /// The child a message to a parent was about.
  final String? childId;

  @override
  State<MeetingsPage> createState() => _MeetingsPageState();
}

class _MeetingsPageState extends State<MeetingsPage> {
  @override
  void initState() {
    super.initState();
    // The store cannot change while the page is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final session = context.read<SessionStore>();
      if (session.me case Guardian(:final id)
          when context
              .read<DirectoryStore>()
              .childrenOf(id)
              .any((c) => c.id == widget.childId)) {
        session.pickChild(widget.childId!);
      }
    });
  }

  @override
  Widget build(BuildContext context) =>
      context.watch<SessionStore>().me is Guardian
      ? const ParentMeetings()
      : const TeacherMeetings();
}
