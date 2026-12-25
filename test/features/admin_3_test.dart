import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/feature.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/admin/applicant_card.dart';
import 'package:school_app/features/admin/cover_card.dart';
import 'package:school_app/features/admin/cover_plan.dart';

import '../support/harness.dart';

/// Finding cover, and taking a family from their first call to a class.
void main() {
  setUpAll(loadAppFonts);

  Finder button(String label) => find.widgetWithText(AppButton, label);

  /// Scrolls something into the middle of the screen, clear of the bars.
  Future<void> show(WidgetTester tester, Finder finder) async {
    await Scrollable.ensureVisible(tester.element(finder), alignment: .45);
    await tester.pump();
  }

  Future<void> press(WidgetTester tester, Finder finder, [int ms = 700]) async {
    await show(tester, finder);
    await tester.tap(finder);
    await settle(tester, ms);
  }

  Future<School> open(
    WidgetTester tester,
    Feature feature, {
    String? arg,
    Role role = Role.admin,
    String? as,
    School? school,
    bool calm = false,
  }) async {
    useScreen(tester, Screens.phone);
    final s = school ?? demoSchool();
    if (as != null) s.session.signInAs(as);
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

  group('cover', () {
    testWidgets('someone free takes the lesson, and someone else instead', (
      tester,
    ) async {
      final s = await open(tester, Feature.cover);
      final cover = s.timetable.covers.firstWhere((c) => !c.isAssigned);
      expect(find.text('lesson has no teacher'), findsOneWidget);
      expect(find.text('The next is today, 1:55 pm.'), findsOneWidget);
      expect(find.text('8B Music'), findsOneWidget);

      // Everyone offered is free, fewest covers first. Those with no other free
      // lesson that day come last.
      final offered = candidatesFor(s.timetable, cover);
      final free = s.timetable.freeTeachers(cover.date, cover.slot);
      expect({for (final c in offered) c.teacher}, free.toSet());
      final covers = [
        for (final c in offered)
          if (c.free > 1) c.covers,
      ];
      expect(covers, [...covers]..sort());

      await tester.tap(find.text(offered.first.teacher.displayName));
      await settle(tester, 1200);
      Cover now() => s.timetable.covers.firstWhere((c) => c.id == cover.id);
      expect(now().coverTeacherId, offered.first.teacher.id);
      expect(find.text('Every lesson has a teacher'), findsOneWidget);
      expect(find.text('Covering for Mr Reyes'), findsOneWidget);
      expect(
        s.inbox.forPerson(offered.first.teacher.id).first.title,
        'You are covering 8B',
      );

      // Change it, look, and keep it.
      final card = find.ancestor(
        of: find.text('8B Music'),
        matching: find.byType(CoverCard),
      );
      Finder on(String label) =>
          find.descendant(of: card, matching: button(label));
      await press(tester, on('Change'));
      expect(
        find.descendant(of: card, matching: find.text('Has it now')),
        findsOneWidget,
      );
      await press(tester, on('Keep as it is'));
      expect(now().coverTeacherId, offered.first.teacher.id);

      // Change it for good.
      await press(tester, on('Change'));
      final other = offered[1].teacher;
      await press(
        tester,
        find.descendant(of: card, matching: find.text(other.displayName)),
        1200,
      );
      expect(now().coverTeacherId, other.id);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a lesson that is covered already can be changed', (
      tester,
    ) async {
      final s = await open(tester, Feature.cover);
      final given = s.timetable.covers.firstWhere(
        (c) => c.isAssigned && c.slot == 5,
      );
      expect(find.text('Already covered'), findsOneWidget);
      await press(tester, button('Change').last);
      final next = candidatesFor(
        s.timetable,
        given,
      ).firstWhere((c) => c.teacher.id != given.coverTeacherId).teacher;
      await press(tester, find.text(next.displayName).last, 1200);
      expect(
        s.timetable.covers.firstWhere((c) => c.id == given.id).coverTeacherId,
        next.id,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('several lessons can be filled at once', (tester) async {
      final s = demoSchool()..session.signInAs(Cast.cho);
      // Mr Costa's leave opens cover for his whole Wednesday.
      final leave = s.leave
          .pendingFor(Cast.cho)
          .firstWhere((r) => r.personId == 'tch-costa');
      s.leave.decide(leave.id, approve: true);
      await open(tester, Feature.cover, school: s);
      final open_ = s.timetable.covers.where((c) => !c.isAssigned).length;
      expect(open_, greaterThan(1));
      await press(tester, button('Fill all $open_ with the first choice'), 900);
      expect(s.timetable.covers.where((c) => !c.isAssigned), isEmpty);
      // Nobody was given two lessons at once.
      final seen = <String>{};
      for (final c in s.timetable.covers) {
        expect(seen.add('${c.coverTeacherId} ${c.date} ${c.slot}'), isTrue);
      }
      expect(find.text('Every lesson has a teacher'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a teacher sees what they cover and who covers for them', (
      tester,
    ) async {
      final s = demoSchool();
      final cover = s.timetable.covers.firstWhere((c) => !c.isAssigned);
      s.timetable.assignCover(cover.id, Cast.okafor);
      await open(tester, Feature.cover, school: s, as: Cast.okafor);
      expect(find.text('You are covering today'), findsOneWidget);
      expect(find.text('8B Music'), findsOneWidget);
      expect(find.text('For Mr Reyes'), findsOneWidget);

      // The panel opens the lesson.
      await tester.tap(find.text('8B Music'));
      await settle(tester, 700);
      expect(find.text('Covering for Mr Reyes'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the teacher who is away sees who has their lessons', (
      tester,
    ) async {
      final s = await open(tester, Feature.cover, as: 'tch-reyes');
      expect(find.text('Taken for you'), findsOneWidget);
      expect(find.textContaining('No teacher yet'), findsOneWidget);
      final taken = s.timetable.covers.firstWhere(
        (c) => c.isAssigned && c.slot == 5,
      );
      expect(
        find.textContaining(
          '${s.directory.nameOf(taken.coverTeacherId)} has it',
        ),
        findsOneWidget,
      );
    });

    testWidgets('a teacher with nothing to cover is told so', (tester) async {
      await open(tester, Feature.cover, as: 'tch-petrov');
      expect(find.text('Nothing to cover'), findsOneWidget);
    });
  });

  group('admissions', () {
    Applicant applicant(School s, String id) =>
        s.admissions.applicants.firstWhere((a) => a.id == id);

    Finder cardOf(String name) => find.ancestor(
      of: find.text(name),
      matching: find.byType(ApplicantCard),
    );
    Finder onCard(String name, String label) =>
        find.descendant(of: cardOf(name), matching: button(label));
    Finder stop(AdmissionStage stage) => find.byWidgetPredicate(
      (w) => w is Pressable && (w.label ?? '').startsWith('${stage.label}, '),
    );

    for (final calm in [false, true]) {
      testWidgets(
        'an applicant goes all the way to a class${calm ? ' without motion' : ''}',
        (tester) async {
          final s = await open(tester, Feature.admissions, calm: calm);
          const name = 'Dina Saleh';
          expect(applicant(s, 'app-3').stage, AdmissionStage.enquiry);

          await press(tester, onCard(name, 'Move to Applied'), 1600);
          expect(applicant(s, 'app-3').stage, AdmissionStage.applied);
          expect(cardOf(name), findsNothing);

          await press(tester, stop(AdmissionStage.applied), 900);
          await press(tester, onCard(name, 'Move to Interview'), 1600);
          await press(tester, stop(AdmissionStage.interview), 900);
          await press(tester, onCard(name, 'Move to Offered'), 1600);
          expect(applicant(s, 'app-3').stage, AdmissionStage.offered);

          await press(tester, stop(AdmissionStage.offered), 900);
          await press(tester, onCard(name, 'Choose a class'), 900);
          // Grade 8 has two classes; the smaller one is chosen to begin with.
          final before = s.directory.studentsIn('8A').length;
          await press(tester, find.text('8A'), 400);
          await press(tester, button('Enrol in 8A'), 2200);

          expect(applicant(s, 'app-3').stage, AdmissionStage.enrolled);
          final student = s.directory.students.firstWhere(
            (p) => p.name == name,
          );
          expect(student.classId, '8A');
          expect(s.directory.studentsIn('8A').length, before + 1);
          expect(
            find.text('$name is in 8A, roll number ${student.roll}.'),
            findsOneWidget,
          );
          expect(find.text('Open their profile'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('pushing a card moves someone on, and undo brings them back', (
      tester,
    ) async {
      final s = await open(tester, Feature.admissions);
      const name = 'Ilse Vermeer';
      await show(tester, cardOf(name));
      // A small push is not enough.
      await tester.drag(cardOf(name), const Offset(60, 0));
      await settle(tester, 600);
      expect(applicant(s, 'app-1').stage, AdmissionStage.enquiry);

      // There is nothing to the left of the first stop.
      await tester.drag(cardOf(name), const Offset(-200, 0));
      await settle(tester, 600);
      expect(applicant(s, 'app-1').stage, AdmissionStage.enquiry);

      await tester.drag(cardOf(name), const Offset(190, 0));
      await settle(tester, 1600);
      expect(applicant(s, 'app-1').stage, AdmissionStage.applied);
      expect(cardOf(name), findsNothing);

      await tester.tap(find.text('Undo'));
      await settle(tester, 1600);
      expect(applicant(s, 'app-1').stage, AdmissionStage.enquiry);
      expect(cardOf(name), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the front desk writes down a new enquiry', (tester) async {
      final s = await open(tester, Feature.admissions, role: Role.frontDesk);
      await tester.tap(button('New enquiry'));
      await settle(tester, 900);

      // Nothing filled in: every field says what it needs.
      await tester.tap(button('Add enquiry'));
      await settle(tester, 400);
      expect(find.text('Enter the student\'s name.'), findsOneWidget);
      expect(find.text('Choose a grade.'), findsOneWidget);
      expect(find.text('Enter who called.'), findsOneWidget);
      expect(find.text('Enter a phone number.'), findsOneWidget);
      final count = s.admissions.applicants.length;

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Toby Marsh');
      await settle(tester, 200);
      expect(
        find.text('Toby Marsh is already here, at Applied.'),
        findsOneWidget,
      );
      await tester.enterText(fields.at(0), 'Nora Lindqvist');
      await press(tester, find.text('Grade 6'), 300);
      await tester.enterText(fields.at(1), 'Per Lindqvist');
      await tester.enterText(fields.at(2), '555 01');
      await settle(tester, 200);
      expect(find.text('That number is too short to call.'), findsOneWidget);
      await tester.enterText(fields.at(2), '+1 202 555 0188');
      await tester.enterText(fields.at(3), 'Asked about the bus.');
      await tester.tap(button('Add enquiry'));
      await settle(tester, 2000);

      expect(s.admissions.applicants.length, count + 1);
      final added = s.admissions.applicants.first;
      expect(
        (added.name, added.grade, added.guardianName, added.phone, added.note),
        (
          'Nora Lindqvist',
          6,
          'Per Lindqvist',
          '+1 202 555 0188',
          'Asked about the bus.',
        ),
      );
      expect(added.stage, AdmissionStage.enquiry);
      expect(find.text('Nora Lindqvist'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an applicant\'s own page keeps a note and moves them', (
      tester,
    ) async {
      final s = await open(tester, Feature.admissions, arg: 'app-7');
      expect(find.text('Zuri Achieng'), findsWidgets);
      await tester.enterText(find.byType(TextField), 'Call on Friday.');
      await settle(tester, 600);
      await press(tester, button('Save note'), 600);
      expect(applicant(s, 'app-7').note, 'Call on Friday.');

      await tester.tap(button('Move to Offered'));
      await settle(tester, 1200);
      expect(applicant(s, 'app-7').stage, AdmissionStage.offered);
      await tester.tap(roundButton('Move back to Interview'));
      await settle(tester, 1200);
      expect(applicant(s, 'app-7').stage, AdmissionStage.interview);

      // Offered and then given a class, all from here.
      await tester.tap(button('Move to Offered'));
      await settle(tester, 1200);
      await tester.tap(button('Choose a class'));
      await settle(tester, 900);
      await press(tester, find.textContaining('Enrol in 8'), 1600);
      expect(applicant(s, 'app-7').stage, AdmissionStage.enrolled);
      expect(button('Open their profile'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a family can be taken off the list, after a question', (
      tester,
    ) async {
      final s = await open(tester, Feature.admissions);
      await tester.tap(find.text('Rohan Pillai'));
      await settle(tester, 1200);
      await press(tester, button('Take off the list'));
      await tester.tap(find.text('Cancel'));
      await settle(tester, 700);
      expect(s.admissions.applicants.any((a) => a.id == 'app-2'), isTrue);

      await press(tester, button('Take off the list'));
      await tester.tap(button('Take off the list').last);
      await settle(tester, 1200);
      expect(s.admissions.applicants.any((a) => a.id == 'app-2'), isFalse);
      expect(find.text('Rohan Pillai'), findsNothing);
      expect(find.text('Rohan Pillai is off the list'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a link to someone who is gone says so', (tester) async {
      await open(tester, Feature.admissions, arg: 'app-999');
      expect(find.text('Not on the list any more'), findsOneWidget);
    });
  });
}
