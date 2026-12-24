import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  const kofi = 'stu-136';

  Future<void> open(
    WidgetTester tester,
    School s,
    Feature feature, {
    String? arg,
    required Role role,
    String? as,
    Size size = const Size(390, 1300),
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    s.session.signInAs(as ?? Cast.demoFor[role]!);
    useScreen(tester, size);
    await tester.pumpWidget(const SizedBox());
    await pumpPage(
      tester,
      s,
      appPages.build(feature, arg),
      role: role,
      textScale: textScale,
      brightness: brightness,
    );
    await settle(tester);
    expect(tester.takeException(), isNull);
  }

  /// Every way a page is checked, with a picture of each.
  Future<void> look(
    WidgetTester tester,
    School s,
    String name,
    Feature feature, {
    String? arg,
    required Role role,
  }) async {
    for (final (tag, size, scale, brightness) in [
      ('light', Screens.phone, 1.0, Brightness.light),
      ('dark', Screens.phone, 1.0, Brightness.dark),
      ('small', Screens.small, 1.6, Brightness.light),
    ]) {
      await open(
        tester,
        s,
        feature,
        arg: arg,
        role: role,
        size: size,
        textScale: scale,
        brightness: brightness,
      );
      await shot(tester, '$name-$tag');
    }
  }

  group('the register', () {
    testWidgets('starts from what the front desk logged, with the time', (
      tester,
    ) async {
      final s = demoSchool()..frontDesk.logLate(kofi, 'Traffic');
      await open(tester, s, Feature.register, arg: '8B', role: Role.teacher);
      expect(find.text('Late 10:24'), findsOneWidget);
      expect(find.textContaining('The front desk logged'), findsOneWidget);
      await look(
        tester,
        s,
        'register-late',
        Feature.register,
        arg: '8B',
        role: Role.teacher,
      );
      await open(tester, s, Feature.register, arg: '8B', role: Role.teacher);
      await tester.tap(find.text('Everyone else is here'));
      await settle(tester, 2500);
      await tester.tap(find.text('Save register'));
      await settle(tester);
      expect(s.attendance.markFor(kofi, tuesday), AttendanceMark.late);
      expect(find.text('Times are from the front desk.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows who has left early', (tester) async {
      final s = demoSchool();
      final pass = s.frontDesk.createPass(
        studentId: Cast.leo,
        createdBy: Cast.anita,
        pickupBy: 'Rosa Fernandes',
        relation: 'Aunt',
        pickupAt: DateTime(2026, 3, 17, 10, 30),
        reason: 'Dentist',
      );
      s.frontDesk.release(pass.id);
      await open(
        tester,
        s,
        Feature.register,
        arg: '5A',
        role: Role.teacher,
        as: Cast.diallo,
      );
      expect(find.text('Left 10:24'), findsOneWidget);
      // And one resting in the sick bay, with no word of why.
      expect(find.text('Sick bay'), findsOneWidget);
      await shot(tester, 'register-left');
      expect(s.inbox.forPerson(Cast.diallo).first.title, 'Leo has left school');
    });

    testWidgets('says that time off has been asked for, and leads to it', (
      tester,
    ) async {
      final s = demoSchool();
      await open(tester, s, Feature.register, arg: '8B', role: Role.teacher);
      expect(
        find.textContaining('asked for time off for Ayaan'),
        findsOneWidget,
      );
      expect(find.text('Asked off'), findsOneWidget);
      await look(
        tester,
        s,
        'register-asked',
        Feature.register,
        arg: '8B',
        role: Role.teacher,
      );
      await open(tester, s, Feature.register, arg: '8B', role: Role.teacher);
      await tester.tap(find.text('Answer'));
      await settle(tester);
      expect(find.text('Approvals'), findsWidgets);
      s.leave.decide('leave-2', approve: true);
      await open(tester, s, Feature.register, arg: '8B', role: Role.teacher);
      expect(find.text('Asked off'), findsNothing);
      expect(find.text('Excused'), findsWidgets);
    });
  });

  group('why a child is away', () {
    /// Resting in the sick bay in the demo school, in 5A.
    Student resting(School s) => s.directory.student(
      s.frontDesk
          .healthVisits()
          .firstWhere(
            (v) => sameDay(v.at, tuesday) && v.outcome == CareOutcome.resting,
          )
          .studentId,
    );

    testWidgets('is for those who look after them', (tester) async {
      final s = demoSchool();
      final id = resting(s).id;
      for (final (role, who) in [
        (Role.frontDesk, null),
        (Role.admin, null),
        (Role.teacher, Cast.diallo),
      ]) {
        await open(
          tester,
          s,
          Feature.studentProfile,
          arg: id,
          role: role,
          as: who,
        );
        expect(find.text('In the sick bay'), findsOneWidget);
        expect(find.textContaining('Stomach ache'), findsOneWidget);
      }
    });

    testWidgets('is not for the rest of the staff', (tester) async {
      final s = demoSchool();
      final id = resting(s).id;
      final stranger = s.directory.staffMembers.firstWhere(
        (t) =>
            t.role == Role.teacher &&
            t.id != Cast.diallo &&
            s.timetable.teachersOf('5A').every((x) => x.teacherId != t.id) &&
            s.timetable.covers.every((c) => c.coverTeacherId != t.id),
      );
      for (final (role, who) in [
        (Role.accountant, null),
        (Role.librarian, null),
        (Role.driver, null),
        (Role.teacher, stranger.id),
      ]) {
        await open(
          tester,
          s,
          Feature.studentProfile,
          arg: id,
          role: role,
          as: who,
        );
        expect(find.text('In the sick bay'), findsOneWidget);
        expect(find.textContaining('Stomach ache'), findsNothing);
      }
      await shot(tester, 'profile-private');
    });
  });

  testWidgets('nobody absent is about to leave early', (tester) async {
    final s = demoSchool();
    final pass = s.frontDesk.passes().firstWhere(
      (p) => p.state == PassState.active && sameDay(p.pickupAt, tuesday),
    );
    final classId = s.directory.student(pass.studentId).classId;
    await open(
      tester,
      s,
      Feature.studentProfile,
      arg: pass.studentId,
      role: Role.admin,
    );
    expect(find.textContaining('Leaves at 11:30'), findsOneWidget);
    s.attendance.correct(
      classId: classId,
      date: tuesday,
      marks: {
        ...s.attendance.register(classId, tuesday)!.marks,
        pass.studentId: AttendanceMark.absent,
      },
      by: Cast.cho,
    );
    await settle(tester);
    expect(find.textContaining('Leaves at'), findsNothing);
  });

  testWidgets('a teacher who is off reads who has their lessons', (
    tester,
  ) async {
    final s = demoSchool();
    s.leave.apply(
      personId: Cast.okafor,
      requestedBy: Cast.okafor,
      kind: LeaveKind.sick,
      from: tuesday,
      to: tuesday,
      reason: 'Flu',
    );
    s.leave.decide(s.leave.madeBy(Cast.okafor).first.id, approve: true);
    final covers = [
      for (final c in s.timetable.covers)
        if (c.absentTeacherId == Cast.okafor && sameDay(c.date, tuesday)) c,
    ];
    s.timetable.assignCover(covers.first.id, Cast.alvarez);
    await open(tester, s, Feature.today, role: Role.teacher);
    expect(find.text('You have time off'), findsOneWidget);
    expect(find.text('Free period'), findsNothing);
    expect(find.text('Take the register'), findsNothing);
    expect(
      find.text('With ${s.directory.nameOf(Cast.alvarez)}'),
      findsOneWidget,
    );
    expect(find.text('Cover to be arranged'), findsNWidgets(covers.length - 1));
    await look(tester, s, 'today-off', Feature.today, role: Role.teacher);
  });

  testWidgets('the new class teacher is asked for the register', (
    tester,
  ) async {
    final s = demoSchool()..directory.setHomeroom('8B', Cast.moreno);
    await open(tester, s, Feature.classes, role: Role.teacher, as: Cast.moreno);
    expect(find.textContaining('8B'), findsWidgets);
    await shot(tester, 'classes-moreno');
    await open(
      tester,
      s,
      Feature.directory,
      arg: Cast.moreno,
      role: Role.parent,
    );
    expect(find.textContaining('Grade 8B'), findsWidgets);
    await open(
      tester,
      s,
      Feature.directory,
      arg: Cast.okafor,
      role: Role.parent,
    );
    expect(find.textContaining('Class teacher of'), findsNothing);
  });
}
