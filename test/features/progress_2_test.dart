import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/progress/exam_facts.dart';
import 'package:school_app/features/progress/report_pdf.dart';
import 'package:school_app/features/progress/report_sheet.dart';

import '../support/harness.dart';

/// Opens [feature] as [role] and lets it settle.
Future<School> open(
  WidgetTester tester,
  Feature feature,
  Role role, {
  School? school,
  String? arg,
  bool calm = false,
}) async {
  useScreen(tester, Screens.phone);
  final s = school ?? demoSchool();
  await pumpPage(
    tester,
    s,
    appPages.build(feature, arg),
    role: role,
    calm: calm,
  );
  await settle(tester);
  return s;
}

/// Brings something into view and taps it.
Future<void> press(WidgetTester tester, Finder what, [int ms = 1000]) async {
  await tester.ensureVisible(what);
  await settle(tester, 500);
  await tester.tap(what);
  await settle(tester, ms);
}

Finder button(String label) => find.widgetWithText(AppButton, label);

/// The name of the page on top, as [AppNavigation.open] gives it.
String? topPage(WidgetTester tester) {
  String? name;
  tester.state<NavigatorState>(find.byType(Navigator).first).popUntil((r) {
    name = r.settings.name;
    return true;
  });
  return name;
}

void main() {
  setUpAll(loadAppFonts);

  group('report card', () {
    testWidgets('shows what the marks say, for both children', (tester) async {
      final s = await open(tester, Feature.reportCard, Role.parent);
      for (final (id, tab) in [(Cast.maya, null), (Cast.leo, 'Leo')]) {
        if (tab != null) await press(tester, find.text(tab), 3200);
        final student = s.directory.student(id);
        final lines = s.exams.report(id, 'ex-mid');
        expect(find.text(student.name), findsOneWidget);
        expect(lines, hasLength(7));
        for (final l in lines) {
          expect(
            find.bySemanticsLabel(
              RegExp(
                '^${DirectoryStore.subject(l.paper.subjectId).name}, '
                '${Fmt.score(l.score)} out of ${l.paper.maxMarks}, '
                'grade ${RegExp.escape(l.grade)}\\.',
              ),
            ),
            findsOneWidget,
          );
        }
        final overall = s.exams.overall(id, 'ex-mid')!;
        expect(find.text('${overall.round()}%'), findsOneWidget);
        expect(
          find.bySemanticsLabel('Overall grade ${gradeFor(overall)}'),
          findsOneWidget,
        );
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('folds up and opens again on another exam', (tester) async {
      final s = await open(tester, Feature.reportCard, Role.student);
      await tester.tap(find.text('Unit test 1'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      // While it folds up, the paper still belongs to the old exam.
      expect(find.text('85%'), findsOneWidget);
      await settle(tester, 3000);
      final overall = s.exams.overall(Cast.maya, 'ex-unit1')!;
      expect(find.text('${overall.round()}%'), findsOneWidget);
      expect(find.text('85%'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('makes a PDF without the share sheet', (tester) async {
      final s = await open(tester, Feature.reportCard, Role.parent);
      final context = tester.element(find.byType(PageFrame));
      final fmt = context.fmt;
      for (final id in [Cast.maya, Cast.leo]) {
        final data = ReportCardData.of(
          context,
          s.directory.student(id),
          s.exams.exam('ex-mid'),
        );
        expect(data.lines, hasLength(7));
        expect(data.principal, 'Dr Cho');
        final bytes = await tester.runAsync(() => buildReportPdf(data, fmt));
        expect(String.fromCharCodes(bytes!.take(5)), '%PDF-');
        expect(bytes.length, greaterThan(8000));
        expect(
          RegExp(r'/Type\s*/Page\b').allMatches(String.fromCharCodes(bytes)),
          hasLength(1),
        );
      }
    });

    testWidgets('shares the PDF under a sensible name', (tester) async {
      const channel = MethodChannel('net.nfet.printing');
      final shared = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        shared.add(call);
        return 1;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      await open(tester, Feature.reportCard, Role.student);
      await tester.tap(button('Share as PDF'));
      for (var i = 0; i < 40 && shared.isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(shared.single.method, 'sharePdf');
      final sent = shared.single.arguments as Map;
      expect(sent['name'], 'maya-fernandes-mid-term-exams-report.pdf');
      expect(String.fromCharCodes((sent['doc'] as Uint8List).take(4)), '%PDF');
      await settle(tester, 1500);
      expect(tester.takeException(), isNull);
    });
  });

  group('exams', () {
    testWidgets('a family counts down and reads the topics', (tester) async {
      final s = await open(tester, Feature.exams, Role.student);
      expect(find.text('Maths in 13 days'), findsOneWidget);
      final paper = s.exams.upcoming('8B').first;
      expect(find.text(paper.topics.first).hitTestable(), findsNothing);
      await press(tester, find.text('Maths').last);
      expect(find.text(paper.topics.first).hitTestable(), findsOneWidget);
      await press(tester, find.text('Mid-term exams'));
      expect(topPage(tester), Feature.reportCard.name);
    });

    testWidgets('a paper being sat is happening now', (tester) async {
      final (s, wait) = tickingSchool();
      wait(DateTime(2026, 3, 30, 9, 40).difference(tuesday));
      await open(tester, Feature.exams, Role.student, school: s);
      expect(find.text('Maths is on now'), findsOneWidget);
      expect(find.textContaining('Ends at 10:30'), findsOneWidget);
    });

    testWidgets('a teacher sees the marks left and opens a paper', (
      tester,
    ) async {
      final s = await open(tester, Feature.exams, Role.teacher);
      final left = [
        for (final c in ['7A', '7B', '8A', '8B'])
          s.exams.marking(s.exams.paper('ex-unit2-$c-science')).left,
      ].reduce((a, b) => a + b);
      expect(find.text('$left'), findsOneWidget);
      expect(find.text('10 of 20 marks in'), findsOneWidget);
      // Entering a mark elsewhere shows here straight away.
      final waiting = s.directory
          .studentsIn('8B')
          .firstWhere(
            (st) => s.exams.mark('ex-unit2-8B-science', st.id) == null,
          );
      s.exams.setMark('ex-unit2-8B-science', waiting.id, 80);
      await settle(tester, 1500);
      expect(find.text('11 of 20 marks in'), findsOneWidget);
      expect(find.text('${left - 1}'), findsOneWidget);
      await press(tester, find.text('11 of 20 marks in'));
      expect(topPage(tester), Feature.gradebook.name);
    });

    testWidgets('the office is refused, then schedules an exam', (
      tester,
    ) async {
      final s = await open(tester, Feature.exams, Role.admin);
      final before = s.exams.exams.length;
      await press(tester, button('Schedule exams'));

      // Nothing filled in: every problem is said next to its field.
      await press(tester, button('Schedule exams'));
      expect(
        find.text('Give it a name, such as Summer exams.'),
        findsOneWidget,
      );
      expect(find.text('Pick the first day.'), findsOneWidget);
      expect(find.text('Choose at least one class.'), findsOneWidget);
      expect(s.exams.exams, hasLength(before));

      // A name that is taken.
      await tester.enterText(find.byType(TextField), 'final exams');
      await settle(tester, 300);
      expect(
        find.text('There is already an exam called final exams.'),
        findsOneWidget,
      );
      await tester.enterText(find.byType(TextField), 'Spring check');

      // The Monday the final exams start on is taken for 8B.
      await press(tester, find.text('8B'));
      await press(tester, find.text('Pick a day'));
      await tester.tap(find.text('30'));
      await tester.tap(find.text('OK'));
      await settle(tester, 900);
      expect(
        find.text(
          '8B already has Maths on Monday 30 March. Start after '
          'Tuesday 7 April.',
        ),
        findsOneWidget,
      );
      await press(tester, button('Schedule exams'));
      expect(find.text('Schedule Spring check?'), findsNothing);
      expect(s.exams.exams, hasLength(before));

      // A free day, for two classes and two subjects fewer.
      await press(tester, find.text('Mon 30 Mar'));
      await tester.tap(find.byIcon(Icons.chevron_right));
      await settle(tester, 500);
      await tester.tap(find.text('8'));
      await tester.tap(find.text('OK'));
      await settle(tester, 900);
      await press(tester, find.text('5A'));
      await press(tester, find.text('Spanish'));
      await press(tester, find.text('Computing'));
      await press(tester, button('Schedule exams'));
      expect(find.text('Schedule Spring check?'), findsOneWidget);
      final families = familiesOf([
        ...s.directory.studentsIn('5A'),
        ...s.directory.studentsIn('8B'),
      ]);
      expect(
        find.textContaining('$families families will be told the dates'),
        findsOneWidget,
      );
      await tester.tap(button('Schedule exams').last);
      await settle(tester, 1500);

      final exam = s.exams.exams.firstWhere((e) => e.name == 'Spring check');
      expect(exam.startsOn, DateTime(2026, 4, 8));
      expect(exam.endsOn, DateTime(2026, 4, 14));
      final papers = s.exams.papers(examId: exam.id);
      expect(papers, hasLength(10));
      expect({for (final p in papers) p.classId}, {'5A', '8B'});
      expect(
        s.inbox.forPerson(Cast.demoFor[Role.parent]!).first.title,
        'Spring check dates are out',
      );
      // Back on the list, which has it, and says what happened.
      expect(find.text('Spring check'), findsOneWidget);
      expect(
        find.text('Spring check scheduled. $families families told.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('papers must end before the school day does', (tester) async {
      await open(tester, Feature.exams, Role.admin);
      await press(tester, button('Schedule exams'));
      final longer = find.bySemanticsLabel(RegExp('^More, Length'));
      await tester.ensureVisible(longer);
      for (var i = 0; i < 8; i++) {
        await tester.tap(longer);
        await tester.pump();
      }
      await settle(tester, 400);
      expect(find.text('3 h'), findsOneWidget);
      expect(find.textContaining('school ends at'), findsNothing);

      Future<void> startAt(String hour) async {
        await press(tester, find.textContaining(RegExp(r'^\d+:00 [ap]m$')));
        await tester.tap(find.byIcon(Icons.keyboard_outlined));
        await settle(tester, 300);
        await tester.enterText(
          find
              .descendant(
                of: find.byType(TimePickerDialog),
                matching: find.byType(TextField),
              )
              .first,
          hour,
        );
        await tester.tap(find.text('PM'));
        await settle(tester, 300);
        await tester.tap(find.text('OK'));
        await settle(tester, 900);
      }

      await startAt('1');
      expect(
        find.text('That would finish at 4:00 pm, and school ends at 2:40 pm.'),
        findsOneWidget,
      );
      await startAt('5');
      expect(
        find.text('Start earlier, because school ends at 2:40 pm.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('results go home only once the office agrees', (tester) async {
      final s = await open(tester, Feature.exams, Role.admin);
      final families = familiesOf(s.directory.students);
      await press(tester, button('Release results'));
      expect(find.text('Release Unit test 2?'), findsOneWidget);
      expect(
        find.textContaining('$families families will be told'),
        findsOneWidget,
      );
      expect(find.textContaining('papers still have'), findsOneWidget);
      await tester.tap(button('Cancel'));
      await settle(tester, 700);
      expect(s.exams.exam('ex-unit2').published, isFalse);

      await press(tester, button('Release results'));
      await tester.tap(button('Release results').last);
      await settle(tester, 1500);
      expect(s.exams.exam('ex-unit2').published, isTrue);
      expect(find.text('RELEASED'), findsOneWidget);
      expect(button('Release results'), findsNothing);
      for (final role in [Role.student, Role.parent]) {
        expect(
          s.inbox.forPerson(Cast.demoFor[role]!).first.link,
          'reportCard:ex-unit2',
        );
      }
      await press(tester, button('See the results'));
      expect(find.text('Unit test 2'), findsWidgets);
      expect(tester.takeException(), isNull);

      // The link in the message now opens the report.
      await tester.pumpWidget(const SizedBox());
      s.session
        ..signOut()
        ..signInAs(Cast.demoFor[Role.student]!);
      await open(
        tester,
        Feature.reportCard,
        Role.student,
        school: s,
        arg: 'ex-unit2',
      );
      expect(button('Share as PDF'), findsOneWidget);
    });

    testWidgets('the office can ask a teacher who is still marking', (
      tester,
    ) async {
      final s = await open(tester, Feature.exams, Role.admin);
      final me = Cast.demoFor[Role.admin]!;
      final before = s.chat.threadsFor(me).length;
      await press(tester, button('Message').first);
      expect(topPage(tester), Feature.chat.name);
      expect(s.chat.threadsFor(me).length, greaterThanOrEqualTo(before));
    });
  });

  group('attendance', () {
    Student kofi(School s) =>
        s.directory.students.firstWhere((st) => st.name == 'Kofi Mbatha');

    testWidgets('one student, with days missed told as spells', (tester) async {
      final s = demoSchool();
      for (final day in [9, 10, 11, 12, 13]) {
        final date = DateTime(2026, 3, day);
        s.attendance.correct(
          classId: '8B',
          date: date,
          by: Cast.okafor,
          marks: {
            ...s.attendance.register('8B', date)!.marks,
            kofi(s).id: AttendanceMark.absent,
          },
        );
      }
      final rate = s.attendance.summary(kofi(s).id).rate;
      await open(
        tester,
        Feature.attendance,
        Role.admin,
        school: s,
        arg: kofi(s).id,
      );
      expect(find.text(Fmt.percent(rate)), findsOneWidget);
      expect(find.text('March'), findsOneWidget);
      expect(find.textContaining('Absent, 5 school days'), findsOneWidget);
      await tester.tap(roundButton('Previous month'));
      await settle(tester, 900);
      expect(find.text('February'), findsOneWidget);
      await press(tester, find.text('9 Mar to 13 Mar'));
      expect(find.text('March'), findsOneWidget);
    });

    testWidgets('a parent reports an absence from here', (tester) async {
      final s = await open(tester, Feature.attendance, Role.parent);
      final rate = s.attendance.summary(Cast.maya).rate;
      expect(find.text(Fmt.percent(rate)), findsOneWidget);
      await press(tester, button('Report an absence'));
      expect(topPage(tester), Feature.leave.name);
    });

    testWidgets('a teacher sees who needs a closer look', (tester) async {
      final s = await open(tester, Feature.attendance, Role.teacher);
      expect(find.text('Not taken yet today'), findsOneWidget);
      final low = [
        for (final st in s.directory.studentsIn('8B'))
          if (s.attendance.summary(st.id).rate < .9) st.name,
      ];
      expect(low, isNotEmpty);
      expect(find.text('${low.length} under 90% this term'), findsOneWidget);
      expect(find.text(low.first), findsOneWidget);

      // Once the register is in, the page follows.
      s.attendance.take(
        classId: '8B',
        date: s.clock.today,
        by: Cast.demoFor[Role.teacher]!,
        marks: {
          for (final st in s.directory.studentsIn('8B'))
            st.id: st.id == kofi(s).id
                ? AttendanceMark.absent
                : AttendanceMark.present,
        },
      );
      await settle(tester, 1500);
      expect(find.text('19'), findsWidgets);
      expect(find.text('of 20 in school today'), findsOneWidget);
      expect(button('Correct the register for 8B'), findsOneWidget);

      await press(tester, find.text('7A'));
      expect(button('Correct the register for 7A'), findsOneWidget);
      await press(tester, button('Correct the register for 7A'));
      expect(topPage(tester), Feature.register.name);
    });

    testWidgets('the office sees every class and opens one', (tester) async {
      final s = await open(tester, Feature.attendance, Role.admin);
      final today = s.attendance.onDate(s.clock.today);
      expect(find.text('${today.present + today.late}'), findsOneWidget);
      expect(find.text('of 156 students in school so far'), findsOneWidget);
      expect(find.text('7 of 8 registers taken'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Grade 8B, register not taken'),
        findsOneWidget,
      );
      await press(tester, find.text('Today'));
      expect(find.text('Grade 8B'), findsOneWidget);
      await press(tester, find.bySemanticsLabel(RegExp('^Grade 7A, ')));
      expect(find.text('Grade 7A'), findsWidgets);
      expect(find.textContaining('Class teacher: '), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('no school at the weekend', (tester) async {
      for (final role in [Role.student, Role.teacher, Role.admin]) {
        await open(
          tester,
          Feature.attendance,
          role,
          school: demoSchool(DateTime(2026, 3, 14, 11)),
        );
        expect(find.text('No school today'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });
}
