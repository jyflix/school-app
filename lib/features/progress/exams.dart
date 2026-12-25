import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/data.dart';
import 'exams_admin.dart';
import 'exams_family.dart';
import 'exams_teacher.dart';

/// Exams, as whoever is asking needs them: when the next paper is, which marks
/// are still to enter, or what is ready to release.
class ExamsPage extends StatelessWidget {
  const ExamsPage({super.key, this.classIds});

  /// The classes that news was about.
  final List<String>? classIds;

  @override
  Widget build(BuildContext context) =>
      switch (context.watch<SessionStore>().role) {
        Role.teacher => const TeacherExams(),
        Role.admin => const AdminExams(),
        _ => FamilyExams(classIds: classIds),
      };
}
