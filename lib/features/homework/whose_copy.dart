import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../data/data.dart';
import 'bits.dart';
import 'student_work.dart';

/// Works out whose copy of a homework to show, and whether this person may see
/// it. [link] is a homework, or `homework/student` where it is about one child
/// of a parent.
class WhoseCopy extends StatefulWidget {
  const WhoseCopy(this.link, {super.key});

  final String link;

  @override
  State<WhoseCopy> createState() => _WhoseCopyState();
}

class _WhoseCopyState extends State<WhoseCopy> {
  late final String _homeworkId = widget.link.split('/').first;

  /// Who the link is about, until the rest of the app is about them too.
  late String? _asked = widget.link.split('/').elementAtOrNull(1);

  @override
  void initState() {
    super.initState();
    // The session cannot change while the page is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _follow();
    });
  }

  /// Makes the rest of the app about the child on this page.
  void _follow() {
    final session = context.read<SessionStore>();
    if (session.role != Role.parent) return;
    final shown = _shown(session, _copies(session));
    if (shown == null) return;
    setState(() => _asked = null);
    session.pickChild(shown.id);
  }

  /// Everyone whose copy this person may read: themself, or each child of
  /// theirs who has this homework.
  List<Student> _copies(SessionStore session) {
    final store = context.read<HomeworkStore>();
    final homework = store.find(_homeworkId);
    return [
      if (homework != null)
        for (final s
            in session.role == Role.parent
                ? store.directory.childrenOf(session.me.id)
                : [session.focusStudent])
          if (store.isFor(homework, s)) s,
    ];
  }

  /// The one the link is about, or else the one who is picked, if they have it.
  Student? _shown(SessionStore session, List<Student> copies) {
    Student? of(String id) => copies.where((s) => s.id == id).firstOrNull;
    return switch (_asked) {
      final asked? => of(asked),
      _ when copies.isEmpty => null,
      _ => of(session.focusStudent.id) ?? copies.first,
    };
  }

  @override
  Widget build(BuildContext context) {
    // Homework can go, and children can change class, while this is open.
    context
      ..watch<HomeworkStore>()
      ..watch<DirectoryStore>();
    final session = context.watch<SessionStore>();
    final copies = _copies(session);
    final student = _shown(session, copies);
    if (student == null) {
      return const GonePage(
        Feature.homework,
        title: 'That homework is gone',
        message: 'Everything set for you is under Homework.',
      );
    }
    return StudentWork(
      homework: context.read<HomeworkStore>().byId(_homeworkId),
      student: student,
      copies: copies,
    );
  }
}
