import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';

typedef Look = ({
  String name,
  Feature page,
  Role role,
  String? arg,
  double height,
});

const looks = <Look>[
  (
    name: 'att-student',
    page: Feature.attendance,
    role: Role.student,
    arg: null,
    height: 1000,
  ),
  (
    name: 'att-kofi',
    page: Feature.attendance,
    role: Role.admin,
    arg: 'KOFI',
    height: 1400,
  ),
  (
    name: 'att-parent',
    page: Feature.attendance,
    role: Role.parent,
    arg: null,
    height: 1000,
  ),
  (
    name: 'att-teacher',
    page: Feature.attendance,
    role: Role.teacher,
    arg: null,
    height: 1700,
  ),
  (
    name: 'att-admin',
    page: Feature.attendance,
    role: Role.admin,
    arg: null,
    height: 1700,
  ),
  (
    name: 'exam-student',
    page: Feature.exams,
    role: Role.student,
    arg: null,
    height: 1400,
  ),
  (
    name: 'exam-teacher',
    page: Feature.exams,
    role: Role.teacher,
    arg: null,
    height: 1700,
  ),
  (
    name: 'exam-admin',
    page: Feature.exams,
    role: Role.admin,
    arg: null,
    height: 1400,
  ),
  (
    name: 'report-student',
    page: Feature.reportCard,
    role: Role.student,
    arg: null,
    height: 1200,
  ),
  (
    name: 'badges-student',
    page: Feature.achievements,
    role: Role.student,
    arg: null,
    height: 1500,
  ),
  (
    name: 'houses-student',
    page: Feature.houses,
    role: Role.student,
    arg: null,
    height: 1300,
  ),
  (
    name: 'progress-student',
    page: Feature.progress,
    role: Role.student,
    arg: null,
    height: 1900,
  ),
  (
    name: 'mood-student',
    page: Feature.mood,
    role: Role.student,
    arg: null,
    height: 1100,
  ),
  (
    name: 'planner-student',
    page: Feature.planner,
    role: Role.student,
    arg: null,
    height: 1100,
  ),
];

void main() {
  setUpAll(loadAppFonts);
  final only = Platform.environment['LOOK'] ?? '';

  for (final l in looks) {
    if (only.isNotEmpty && !only.split(',').any(l.name.contains)) continue;
    testWidgets(l.name, (tester) async {
      for (final b in Brightness.values) {
        useScreen(tester, Size(390, l.height));
        final school = demoSchool();
        final arg = l.arg == 'KOFI'
            ? school.directory.students
                  .firstWhere((s) => s.name == 'Kofi Mbatha')
                  .id
            : l.arg;
        await pumpPage(
          tester,
          school,
          appPages.build(l.page, arg),
          role: l.role,
          brightness: b,
        );
        await settle(tester, 4500);
        await shot(tester, '${l.name}-${b.name}');
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }
    });
  }
}
