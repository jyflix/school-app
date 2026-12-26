import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/progress/report_pdf.dart';
import 'package:school_app/features/progress/report_sheet.dart';
import 'package:school_app/features/progress/school_building.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<void> open(
    WidgetTester tester,
    School s,
    Feature feature, {
    Role role = Role.student,
    String? as,
    Size size = const Size(390, 1500),
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    s.session.signInAs(as ?? Cast.demoFor[role]!);
    useScreen(tester, size);
    await tester.pumpWidget(const SizedBox());
    await pumpPage(
      tester,
      s,
      appPages.build(feature, null),
      role: role,
      textScale: textScale,
      brightness: brightness,
    );
    await settle(tester);
    expect(tester.takeException(), isNull);
  }

  Future<void> look(
    WidgetTester tester,
    School s,
    String name,
    Feature feature,
  ) async {
    for (final (tag, size, scale, brightness) in [
      ('light', const Size(390, 1500), 1.0, Brightness.light),
      ('dark', const Size(390, 1500), 1.0, Brightness.dark),
      ('small', const Size(320, 2200), 1.6, Brightness.light),
    ]) {
      await open(
        tester,
        s,
        feature,
        size: size,
        textScale: scale,
        brightness: brightness,
      );
      await shot(tester, '$name-$tag');
    }
  }

  /// Releases the exam 8B is still being marked for, with Science to come.
  Exam releaseEarly(School s) {
    final exam = s.exams.exams.lastWhere(
      (e) =>
          !e.published &&
          s.exams.report(Cast.maya, e.id).isNotEmpty &&
          s.exams.unmarked(Cast.maya, e.id).isNotEmpty,
    );
    s.exams.publish(exam.id);
    return exam;
  }

  testWidgets('a paper still to be marked does not look like a drop', (
    tester,
  ) async {
    final s = demoSchool();
    releaseEarly(s);
    await open(tester, s, Feature.progress);
    expect(find.textContaining('Down 1 point'), findsNothing);
    expect(find.text('Science has no mark yet'), findsOneWidget);
    await look(tester, s, 'progress-early', Feature.progress);
    await open(tester, s, Feature.reportCard);
    expect(find.text('Science'), findsOneWidget);
    expect(find.text('No mark yet'), findsOneWidget);
    await look(tester, s, 'report-early', Feature.reportCard);
  });

  testWidgets('results stay when a student changes class', (tester) async {
    final s = demoSchool()..directory.moveToClass(Cast.maya, '8A');
    await open(tester, s, Feature.reportCard);
    expect(find.text('No report yet'), findsNothing);
    expect(find.textContaining('Grade 8B'), findsOneWidget);
    expect(find.textContaining('roll number'), findsNothing);
    await open(tester, s, Feature.progress);
    expect(find.text('No results yet'), findsNothing);
    await open(tester, s, Feature.exams);
    expect(find.text('Results'), findsOneWidget);
  });

  testWidgets('the printed report names what is still to come', (tester) async {
    final s = demoSchool();
    final exam = releaseEarly(s);
    late BuildContext page;
    await pumpPage(
      tester,
      s,
      Builder(
        builder: (context) {
          page = context;
          return const SizedBox();
        },
      ),
    );
    final data = ReportCardData.of(page, s.directory.student(Cast.maya), exam);
    expect(data.unmarked, ['Science']);
    final bytes = await tester.runAsync(() => buildReportPdf(data, page.fmt));
    expect(bytes, isNotEmpty);
  });

  group('attendance today', () {
    testWidgets('is true for someone who joined after the register', (
      tester,
    ) async {
      final s = demoSchool()..directory.moveToClass(Cast.maya, '8A');
      await open(tester, s, Feature.attendance);
      expect(find.textContaining('has not been taken yet'), findsNothing);
      expect(
        find.text(
          'Today\u2019s register was taken before you joined the class',
        ),
        findsOneWidget,
      );
      await open(tester, s, Feature.today, role: Role.parent);
      expect(find.textContaining('not in yet'), findsNothing);
      expect(
        find.textContaining('taken before Maya joined the class'),
        findsOneWidget,
      );
      await shot(tester, 'parent-joined');
    });

    testWidgets('has the time a late student came in', (tester) async {
      final s = demoSchool()..frontDesk.logLate(Cast.maya, 'Traffic');
      await open(tester, s, Feature.attendance);
      expect(find.text('You were late today, in at 10:24 am'), findsOneWidget);
      await open(tester, s, Feature.today, role: Role.parent);
      expect(find.text('In school, came late'), findsOneWidget);
      expect(find.textContaining('Came in at 10:24 am'), findsOneWidget);
    });
  });

  group('the to-do list', () {
    testWidgets('is centred when it is empty', (tester) async {
      final s = demoSchool();
      for (final t in s.learning.tasksFor(Cast.okafor)) {
        s.learning.removeTask(t.id);
      }
      await open(
        tester,
        s,
        Feature.planner,
        role: Role.teacher,
        size: Screens.phone,
      );
      expect(
        tester.getCenter(find.text('Nothing on your list')).dx,
        closeTo(195, 1),
      );
      await shot(tester, 'planner-empty');
    });

    testWidgets('says when overdue homework was due', (tester) async {
      // Homework for today closes at 5 pm.
      final s = demoSchool(DateTime(2026, 3, 17, 20, 30));
      await open(tester, s, Feature.planner);
      expect(find.textContaining('homework, Today'), findsNothing);
      expect(find.textContaining('was due at 5:00 pm'), findsWidgets);
      await shot(tester, 'planner-late');
    });
  });

  testWidgets('the clock on the tower tells the school time', (tester) async {
    for (final (hour, minute) in [(8, 25), (12, 0), (13, 50)]) {
      await open(
        tester,
        demoSchool(DateTime(2026, 3, 17, hour, minute)),
        Feature.attendance,
        role: Role.admin,
      );
      final front = find
          .descendant(
            of: find.byType(SchoolBuilding),
            matching: find.byType(CustomPaint),
          )
          .first;
      final middle = Offset(tester.getSize(front).width / 2, 47);
      final hands = <Offset>[];
      expect(
        front,
        paints..everything((method, arguments) {
          if (method == #drawLine && arguments.first == middle) {
            hands.add((arguments[1] as Offset) - middle);
          }
          return true;
        }),
      );
      double turns(Offset hand) => (hand.direction / (2 * math.pi) + .25) % 1;
      final [long, short] = hands;
      expect(long.distance, greaterThan(short.distance));
      expect(turns(long), closeTo(minute / 60, .001));
      expect(turns(short), closeTo((hour % 12 + minute / 60) / 12, .001));
    }
  });
}
