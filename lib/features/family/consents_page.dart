import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../data/data.dart';
import 'consents_parent.dart';
import 'consents_staff.dart';
import 'family_bits.dart';
import 'slip_page.dart';
import 'slip_replies.dart';

/// Permission slips: to sign for a parent, to send and chase for staff.
class ConsentsPage extends StatelessWidget {
  const ConsentsPage({super.key, this.id});

  /// A slip to open straight away.
  final String? id;

  static const _gone = GonePage(
    Feature.consents,
    title: 'That slip is gone',
    message:
        'It may have been sent to another class. Yours are under '
        'Permission slips.',
  );

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionStore>();
    final me = session.me;
    final family = context.watch<FamilyStore>();
    final directory = context.watch<DirectoryStore>();
    if (me is! Guardian) {
      if (id == null) return const StaffSlips();
      final form = family.form(id!);
      return form == null || !SlipScope.canSee(directory, me, form)
          ? _gone
          : SlipReplies(id!);
    }
    if (id == null) return const ParentSlips();
    final form = family.form(id!);
    final asked = [
      for (final c in directory.childrenOf(me.id))
        if (form != null && form.classIds.contains(c.classId)) c,
    ];
    if (asked.isEmpty) return _gone;
    // The child in focus, unless only another one still needs an answer.
    final inOrder = [
      ...asked.where((c) => c.id == session.focusStudent.id),
      ...asked,
    ];
    final child =
        inOrder.where((c) => form!.answerFor(c.id) == null).firstOrNull ??
        inOrder.first;
    return SlipPage(formId: id!, studentId: child.id);
  }
}
