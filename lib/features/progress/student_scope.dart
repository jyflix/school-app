import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// Works out which student a page is about, and whether this person may see it.
///
/// Without an [id] it is the student themself, or the child a parent has
/// picked. With one, as links have, staff see that student, and a parent is
/// switched to that child so the rest of the app follows.
class StudentScope extends StatefulWidget {
  const StudentScope({
    super.key,
    required this.id,
    required this.title,
    required this.builder,
  });

  final String? id;

  /// The page title, for when there is nobody to show.
  final String title;
  final Widget Function(BuildContext context, Student student) builder;

  @override
  State<StudentScope> createState() => _StudentScopeState();
}

class _StudentScopeState extends State<StudentScope> {
  /// The child a link asked for, until the session has switched to them.
  late String? _asked = widget.id;

  @override
  void initState() {
    super.initState();
    if (_asked == null || context.read<SessionStore>().role != Role.parent) {
      return;
    }
    // The session cannot change while the page is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final session = context.read<SessionStore>();
      final directory = context.read<DirectoryStore>();
      if (directory.childrenOf(session.me.id).any((c) => c.id == widget.id)) {
        session.pickChild(widget.id!);
        setState(() => _asked = null);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionStore>();
    final directory = context.watch<DirectoryStore>();
    final asked = _asked;
    final Student? student;
    if (asked == null) {
      student = session.focusStudent;
    } else {
      final found = directory.find(asked);
      final allowed = switch (session.me) {
        Student me => me.id == asked,
        Guardian me => directory.childrenOf(me.id).any((c) => c.id == asked),
        Staff _ => true,
      };
      student = found is Student && allowed ? found : null;
    }
    if (student == null) {
      return PageFrame(
        title: widget.title,
        children: const [
          EmptyState(
            title: 'Student not found',
            message: 'They may have left the school.',
            moment: 1.25,
          ),
        ],
      );
    }
    return widget.builder(context, student);
  }
}

/// `1st`, `2nd`, `3rd`, `4th`, `11th`, `22nd`.
String ordinal(int n) => switch ((n % 100, n % 10)) {
  (11 || 12 || 13, _) => '${n}th',
  (_, 1) => '${n}st',
  (_, 2) => '${n}nd',
  (_, 3) => '${n}rd',
  _ => '${n}th',
};
