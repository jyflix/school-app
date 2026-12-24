import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/feature.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/admin/admin.dart';
import 'package:school_app/features/admin/applicant_page.dart';
import 'package:school_app/features/admin/findings.dart';
import 'package:school_app/features/admin/insight_charts.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  Finder button(String label) =>
      find.byWidgetPredicate((w) => w is AppButton && w.label == label);

  Future<void> press(WidgetTester tester, Finder what, [int ms = 1200]) async {
    await tester.ensureVisible(what);
    await settle(tester, 300);
    await tester.tap(what);
    await settle(tester, ms);
  }

  Future<void> open(
    WidgetTester tester,
    School school,
    Feature feature, {
    String? arg,
    String as = Cast.cho,
    Size size = const Size(390, 2400),
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    if (!school.session.isSignedIn) school.session.signInAs(as);
    useScreen(tester, size);
    await pumpPage(
      tester,
      school,
      feature == Feature.today
          ? const AdminToday()
          : appPages.build(feature, arg),
      textScale: textScale,
      brightness: brightness,
    );
    await settle(tester);
  }

  void takeOff(School s, String staffId, DateTime day) {
    s.leave.apply(
      personId: staffId,
      requestedBy: staffId,
      kind: LeaveKind.sick,
      from: day,
      to: day,
      reason: 'Flu.',
    );
    s.leave.decide(s.leave.madeBy(staffId).first.id, approve: true);
  }

  testWidgets(
    'a teacher who left leaves work for the principal, not requests',
    (tester) async {
      final s = demoSchool();
      await open(tester, s, Feature.people, arg: Cast.costa);
      await press(tester, button('Mark as left'));
      await press(tester, button('Mark as left').last);
      expect(s.directory.person(Cast.costa).active, isFalse);
      expect(
        s.leave.pendingFor(Cast.cho).where((r) => r.personId == Cast.costa),
        isEmpty,
      );
      final behind = s.timetable.lessonsLeftBehind.length;
      expect(behind, 24);

      await open(tester, s, Feature.today);
      expect(
        find.textContaining(
          'lessons a week need a new teacher',
          findRichText: true,
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('class needs a class teacher', findRichText: true),
        findsOneWidget,
      );
      expect(find.textContaining('Mr Costa tomorrow'), findsNothing);
      await shot(tester, 'left-today');

      await open(tester, s, Feature.cover);
      final open_ = s.timetable.covers.where((c) => !c.isAssigned).length;
      expect(open_, greaterThan(10));
      expect(find.text('lessons have no teacher'), findsOneWidget);
      expect(find.text('Has left'), findsWidgets);
      await shot(tester, 'left-cover');

      await open(tester, s, Feature.school, arg: 'classes');
      expect(find.text('Needs a class teacher'), findsOneWidget);
      await shot(tester, 'left-school');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('the only librarian can leave, and the principal hears why', (
    tester,
  ) async {
    final s = demoSchool();
    await open(tester, s, Feature.people, arg: Cast.duarte);
    await press(tester, button('Mark as left'));
    expect(find.textContaining('come to you'), findsOneWidget);
    await press(tester, button('Mark as left').last);
    expect(s.directory.person(Cast.duarte).active, isFalse);
    expect(s.directory.firstWithRole(Role.librarian).id, Cast.cho);
  });

  testWidgets('the principal asks whoever is with the class for its register', (
    tester,
  ) async {
    final s = demoSchool();
    takeOff(s, Cast.okafor, s.clock.today);
    await open(tester, s, Feature.today);
    // Nobody has 8B now, so there is nobody to ask.
    expect(button('Ask Mr Okafor'), findsNothing);

    final now = s.timetable.coverFor(s.clock.today, '8B', 3)!;
    final standIn = s.timetable.freeTeachers(now.date, 3).first;
    s.timetable.assignCover(now.id, standIn.id);
    await settle(tester);
    expect(button('Ask ${standIn.displayName}'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('news of a changed timetable opens on the child it is about', (
    tester,
  ) async {
    final s = demoSchool()..session.signInAs(Cast.anita);
    s.session.pickChild(Cast.maya);
    await open(tester, s, Feature.timetable, arg: '5A', as: Cast.anita);
    expect(s.session.focusStudent.id, Cast.leo);
    expect(find.text('Grade 5A'), findsWidgets);
  });

  testWidgets('large text never breaks a word in two', (tester) async {
    final s = demoSchool();
    s.directory.setActive(Cast.whitlock, active: false);
    s.timetable.realignCovers();
    for (final (f, arg) in const [
      (Feature.today, null),
      (Feature.cover, null),
      (Feature.school, null),
      (Feature.school, 'bells'),
      (Feature.canteen, null),
    ]) {
      await open(
        tester,
        s,
        f,
        arg: arg,
        size: const Size(320, 1700),
        textScale: 1.6,
      );
      expect(brokenWords(tester), isEmpty, reason: '${f.name} $arg');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('insights and the fees page agree on what is paid', (
    tester,
  ) async {
    final s = demoSchool();
    final (:billed, :paid) = s.finance.billedSince(s.attendance.termStart);
    final share = Fmt.percent(paid / billed);
    await open(tester, s, Feature.insights);
    expect(find.textContaining('$share of what was billed'), findsOneWidget);
    await open(tester, s, Feature.invoices);
    expect(find.textContaining(share), findsWidgets);
  });

  testWidgets('no number is written twice beside a chart', (tester) async {
    final s = demoSchool();
    final grades = gradeResults(s.exams, s.exams.published);
    await pumpPage(
      tester,
      s,
      Scaffold(body: ResultsChart(s.exams.published, grades)),
    );
    await settle(tester);
    final chart = tester.widget<LineChart>(find.byType(LineChart));
    final axis = niceAxis(chart.low!, chart.high!);
    final marks = [
      for (var v = axis.low; v <= axis.high + .001; v += axis.step)
        chart.axisFormat!(v),
    ];
    expect(marks.toSet(), hasLength(marks.length));
  });

  testWidgets('a double tap moves an applicant one step', (tester) async {
    final s = demoSchool();
    final a = s.admissions.at(AdmissionStage.enquiry).first;
    s.session.signInAs(Cast.cho);
    useScreen(tester, const Size(390, 900));
    await pumpPage(tester, s, ApplicantPage(a.id));
    await settle(tester);
    final on = find.byWidgetPredicate(
      (w) => w is AppButton && w.label.startsWith('Move to'),
    );
    await tester.tap(on);
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(on);
    await settle(tester, 1500);
    AdmissionStage stage() =>
        s.admissions.applicants.firstWhere((x) => x.id == a.id).stage;
    expect(stage(), AdmissionStage.applied);
    await tester.tap(on);
    await settle(tester, 1500);
    expect(stage(), AdmissionStage.interview);
  });

  test('someone with a class cannot be moved back or enrolled twice', () {
    final s = demoSchool();
    final a = s.admissions.at(AdmissionStage.offered).first;
    final before = s.directory.students.length;
    s.directory.setActive(
      s.directory.classById('5A').homeroomTeacherId,
      active: false,
    );
    expect(s.admissions.enrol(a.id, '5A'), isNotNull);
    expect(
      s.inbox
          .forPerson(s.directory.classById('5A').homeroomTeacherId)
          .any((n) => n.title.contains(a.name)),
      isFalse,
    );
    s.admissions.move(a.id, AdmissionStage.offered);
    expect(s.admissions.enrol(a.id, '5B'), isNull);
    expect(s.directory.students.length, before + 1);
  });

  testWidgets('no lunch is cooked for a student who has left', (tester) async {
    final s = demoSchool();
    final before = s.canteen.balance(Cast.maya);
    for (final day in [s.clock.today, nextSchoolDay(s.clock.today)]) {
      s.canteen.order(Cast.maya, day, [s.canteen.menuOn(day).last.id]);
    }
    await open(tester, s, Feature.people, arg: Cast.maya);
    await press(tester, button('Mark as left'));
    await press(tester, button('Mark as left').last);
    expect(s.directory.person(Cast.maya).active, isFalse);
    expect(s.canteen.orderFor(Cast.maya, s.clock.today), isNull);
    expect(s.canteen.balance(Cast.maya), before);
  });

  testWidgets('someone looking for a child is not sent to an absent teacher', (
    tester,
  ) async {
    final s = demoSchool();
    takeOff(s, Cast.okafor, s.clock.today);
    await open(tester, s, Feature.people, arg: Cast.maya);
    expect(
      find.textContaining('Nobody is covering for Mr Okafor'),
      findsOneWidget,
    );
  });
}

/// Every text on screen with a word too long for its line. Addresses may break
/// at marked places, which the measure does not know about.
List<String> brokenWords(WidgetTester tester) => [
  for (final p in tester.allRenderObjects.whereType<RenderParagraph>())
    if (!p.text.toPlainText().contains('\u200B') &&
        p.getMinIntrinsicWidth(double.infinity) > p.size.width + 1)
      p.text.toPlainText(),
];
