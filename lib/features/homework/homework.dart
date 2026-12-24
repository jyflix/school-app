import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../data/data.dart';
import 'marked_page.dart';
import 'marking_tab.dart';
import 'set_detail.dart';
import 'set_form.dart';
import 'set_list.dart';
import 'student_list.dart';
import 'student_work.dart';

/// Pages for this part of the app.
final homeworkPages = <Feature, PageBuilder>{
  Feature.homework: _Homework.new,
  Feature.marking: (arg) =>
      arg == null ? const MarkingTab() : MarkingLink(arg),
};

/// Homework looks different from each side of the desk. [arg] is a homework's
/// id, or for teachers `new` or `new-8B` to set some.
class _Homework extends StatelessWidget {
  const _Homework(this.arg);

  final String? arg;

  @override
  Widget build(BuildContext context) {
    final teaches = context.select(
      (SessionStore s) => s.role == Role.teacher,
    );
    return switch (arg) {
      null => teaches ? const SetList() : const StudentList(),
      'new' when teaches => const SetForm(announce: true),
      final a when teaches && a.startsWith('new-') => SetForm(
        classId: a.substring(4),
        announce: true,
      ),
      final id => teaches ? SetDetail(id) : StudentWork(id),
    };
  }
}
