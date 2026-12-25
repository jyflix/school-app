import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/child_switch.dart';
import '../../app/nav.dart';
import '../../data/data.dart';
import 'attendance_class.dart';
import 'attendance_school.dart';
import 'attendance_student.dart';

/// Who has been in school: one student, a class, or everyone, depending on who
/// is asking.
class AttendancePage extends StatelessWidget {
  const AttendancePage({super.key, this.studentId});

  final String? studentId;

  @override
  Widget build(BuildContext context) {
    final role = context.watch<SessionStore>().role;
    if (studentId == null && role.isStaff) {
      return role == Role.teacher
          ? const ClassAttendance()
          : const SchoolAttendance();
    }
    return StudentScope(
      id: studentId,
      title: Feature.attendance.title,
      builder: (context, student) => StudentAttendance(student),
    );
  }
}
