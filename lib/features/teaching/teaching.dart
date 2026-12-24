import '../../app/nav.dart';
import 'class_page.dart';
import 'classes_page.dart';
import 'gradebook_page.dart';
import 'merits_page.dart';
import 'register_page.dart';
import 'student_profile.dart';

export 'teacher_today.dart';

/// Pages in this area.
final teachingPages = <Feature, PageBuilder>{
  Feature.classes: (arg) => arg == null ? const ClassesPage() : ClassPage(arg),
  Feature.register: (arg) => RegisterPage(classId: arg),
  Feature.gradebook: (arg) => GradebookPage(paperId: arg),
  Feature.merits: (arg) => MeritsPage(startWith: arg),
  Feature.studentProfile: (arg) => StudentProfilePage(studentId: arg),
};
