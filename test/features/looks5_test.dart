import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/teaching/student_profile.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  for (final dark in [false, true]) {
    final b = dark ? Brightness.dark : Brightness.light;
    final tag = dark ? 'dark' : 'light';
    testWidgets('maya $tag', (tester) async {
      useScreen(tester, const Size(390, 2300));
      await pumpPage(
        tester,
        demoSchool(),
        const StudentProfilePage(studentId: Cast.maya),
        role: Role.teacher,
        brightness: b,
      );
      await settle(tester, 1800);
      await shot(tester, 'student-maya-$tag');
      expect(tester.takeException(), isNull);
    });
  }
  for (final (id, name, role) in [
    ('stu-010', 'sickbay', Role.frontDesk),
    ('stu-080', 'pass', Role.frontDesk),
    ('stu-145', 'allergy', Role.driver),
  ]) {
    testWidgets(name, (tester) async {
      useScreen(tester, const Size(390, 1500));
      await pumpPage(
        tester,
        demoSchool(),
        StudentProfilePage(studentId: id),
        role: role,
      );
      await settle(tester, 1800);
      await shot(tester, 'student-$name');
      expect(tester.takeException(), isNull);
    });
  }
}
