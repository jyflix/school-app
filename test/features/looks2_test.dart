import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/teaching/class_page.dart';
import 'package:school_app/features/teaching/classes_page.dart';
import 'package:school_app/features/teaching/teaching.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  for (final dark in [false, true]) {
    final b = dark ? Brightness.dark : Brightness.light;
    final tag = dark ? 'dark' : 'light';
    testWidgets('today $tag', (tester) async {
      useScreen(tester, const Size(390, 1700));
      await pumpPage(
        tester,
        demoSchool(),
        const TeacherToday(),
        role: Role.teacher,
        brightness: b,
      );
      await settle(tester);
      await shot(tester, 'today-$tag');
      expect(tester.takeException(), isNull);
    });
    testWidgets('classes $tag', (tester) async {
      useScreen(tester, const Size(390, 900));
      await pumpPage(
        tester,
        demoSchool(),
        const ClassesPage(),
        role: Role.teacher,
        brightness: b,
      );
      await settle(tester);
      await shot(tester, 'classes-$tag');
      expect(tester.takeException(), isNull);
    });
    testWidgets('class $tag', (tester) async {
      useScreen(tester, const Size(390, 2600));
      final s = demoSchool();
      s.attendance.take(
        classId: '8B',
        date: tuesday,
        by: Cast.okafor,
        marks: {
          ...s.attendance.suggested('8B', tuesday),
          'stu-136': AttendanceMark.late,
          'stu-137': AttendanceMark.absent,
        },
      );
      await pumpPage(
        tester,
        s,
        const ClassPage('8B'),
        role: Role.teacher,
        brightness: b,
      );
      await settle(tester);
      await shot(tester, 'class-$tag');
      expect(tester.takeException(), isNull);
    });
  }
}
