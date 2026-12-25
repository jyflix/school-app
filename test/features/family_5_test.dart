import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/family/leave_letter.dart';
import 'package:school_app/features/family/sick_bed.dart';

import '../support/harness.dart';

Widget _page(Feature feature, [String? arg]) => appPages.build(feature, arg);

Future<void> _tap(WidgetTester tester, Finder what, {int wait = 700}) async {
  await tester.ensureVisible(what);
  await settle(tester, 300);
  await tester.tap(what);
  await settle(tester, wait);
}

Future<void> _frames(WidgetTester tester, String name, List<int> at) async {
  var passed = 0;
  for (final ms in at) {
    while (passed < ms) {
      final step = ms - passed < 50 ? ms - passed : 50;
      await tester.pump(Duration(milliseconds: step));
      passed += step;
    }
    await shot(tester, '$name-${ms.toString().padLeft(4, '0')}');
  }
}

/// Types into the text field under a label.
Future<void> _write(WidgetTester tester, Finder field, String text) async {
  await tester.ensureVisible(field);
  await settle(tester, 200);
  await tester.enterText(field, text);
  await settle(tester, 200);
}

void main() {
  setUpAll(loadAppFonts);

  group('sick bay', () {
    testWidgets('logging a visit names what is missing and shows allergies', (
      tester,
    ) async {
      useScreen(tester, const Size(390, 1300));
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        _page(Feature.health),
        role: Role.frontDesk,
      );
      await settle(tester);
      expect(find.text('1 student resting now'), findsOneWidget);
      await _tap(tester, find.text('Log a visit'), wait: 1300);
      await _tap(tester, find.text('Log the visit'));
      expect(find.text('Choose who came to the sick bay.'), findsOneWidget);
      expect(find.textContaining('Write what is wrong.'), findsOneWidget);
      expect(find.text('Write what you did for them.'), findsOneWidget);
      expect(find.text('Say where they are now.'), findsOneWidget);
      await shot(tester, 'visit-refused');
      final before = school.frontDesk.healthVisits().length;

      await _tap(tester, find.text('Choose a student'), wait: 900);
      await _write(tester, find.byType(TextField).last, 'Leo Fern');
      await _tap(tester, find.text('Leo Fernandes').last, wait: 900);
      // Before anything else about the visit.
      expect(find.text('Leo is allergic to'), findsOneWidget);
      expect(find.text('peanuts'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('peanuts')).dy,
        lessThan(tester.getTopLeft(find.text('What is wrong')).dy),
      );

      await _tap(tester, find.text('Headache'));
      await _tap(tester, find.text('Rest'));
      await _tap(tester, find.text('Cold pack'));
      await _tap(tester, find.text('Resting'));
      expect(find.textContaining('Anita Fernandes will get'), findsOneWidget);
      await shot(tester, 'visit-filled');
      await _tap(tester, find.text('Log the visit'), wait: 1500);

      final visits = school.frontDesk.healthVisits();
      expect(visits, hasLength(before + 1));
      final visit = visits.first;
      expect(visit.studentId, Cast.leo);
      expect(visit.complaint, 'Headache');
      expect(visit.outcome, CareOutcome.resting);
      expect(visit.care, startsWith('Rest'));
      expect(find.text('2 students resting now'), findsOneWidget);
      expect(find.text('Allergic to peanuts'), findsOneWidget);
      expect(find.byType(SickBed), findsNWidgets(2));
      expect(
        school.inbox.forPerson(Cast.anita).first.link,
        'health:${Cast.leo}',
      );
      await shot(tester, 'sick-bay-two');
    });

    testWidgets('the outcome changes later, and the bed is free again', (
      tester,
    ) async {
      useScreen(tester, const Size(390, 1000));
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        _page(Feature.health),
        role: Role.frontDesk,
      );
      await settle(tester);
      await _tap(tester, find.text('Aarav Mendoza'), wait: 900);
      await shot(tester, 'visit-outcome');
      await _tap(tester, find.text('Back to class').last, wait: 1200);
      final visit = school.frontDesk.healthVisits().firstWhere(
        (v) => v.id == 'hv-2',
      );
      expect(visit.outcome, CareOutcome.backToClass);
      expect(find.text('Nobody is resting'), findsOneWidget);
      expect(find.text('Free'), findsOneWidget);
      // Still listed, under what happened earlier today.
      expect(find.text('Aarav Mendoza'), findsOneWidget);
    });

    testWidgets('looking someone up, and changing their allergies', (
      tester,
    ) async {
      useScreen(tester, const Size(390, 1200));
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        _page(Feature.health),
        role: Role.frontDesk,
      );
      await settle(tester);
      await _tap(tester, roundButton('Look up a student'), wait: 900);
      await _write(tester, find.byType(TextField).last, 'Maya Fern');
      await _tap(tester, find.text('Maya Fernandes').last, wait: 1500);
      expect(find.text('No allergies on record'), findsOneWidget);
      expect(find.text('Call home'), findsOneWidget);

      await _tap(tester, find.text('Edit allergies'), wait: 900);
      await _tap(tester, find.text('Eggs'));
      await _write(tester, find.byType(TextField).last, 'Bee stings');
      await shot(tester, 'allergies-edit');
      await _tap(tester, find.text('Save allergies'), wait: 1200);
      expect((school.directory.person(Cast.maya) as Student).allergies, [
        'Eggs',
        'Bee stings',
      ]);
      expect(find.text('eggs and bee stings'), findsOneWidget);
      await shot(tester, 'health-desk');

      // The form that opens from here already knows who it is about.
      await _tap(tester, find.text('Log a visit'), wait: 1300);
      expect(find.text('Maya Fernandes, 8B'), findsOneWidget);
      expect(find.text('eggs and bee stings'), findsWidgets);
    });
  });

  group('health card', () {
    testWidgets('each child has one, and a change goes to the front desk', (
      tester,
    ) async {
      useScreen(tester, const Size(390, 1100));
      final school = demoSchool();
      await pumpPage(tester, school, _page(Feature.health), role: Role.parent);
      await settle(tester);
      expect(find.text('No allergies on record'), findsOneWidget);
      expect(find.text('Felt dizzy'), findsOneWidget);
      await _tap(tester, find.text('Leo').first, wait: 1200);
      expect(find.text('Leo is allergic to'), findsOneWidget);
      expect(find.text('Bumped elbow in PE'), findsOneWidget);

      await _tap(tester, find.text('Tell the front desk'), wait: 900);
      await _tap(tester, find.text('Send message'));
      expect(find.text('Write what the school should know.'), findsOneWidget);
      await _write(
        tester,
        find.byType(TextField).last,
        'He carries an adrenaline pen now.',
      );
      await _tap(tester, find.text('Send message'), wait: 1500);
      final thread = school.chat.openWith(Cast.anita, Cast.mbeki);
      expect(
        thread.messages.last.text,
        'Leo Fernandes, 5A, health card: He carries an adrenaline pen now.',
      );
    });

    testWidgets('a link opens the right child, whoever is in focus', (
      tester,
    ) async {
      useScreen(tester, Screens.phone);
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        _page(Feature.health, Cast.leo),
        role: Role.parent,
      );
      await settle(tester);
      expect(find.text('Leo is allergic to'), findsOneWidget);
      expect(school.session.focusStudent.id, Cast.leo);
      await _tap(tester, find.text('Maya').first, wait: 1200);
      expect(find.text('No allergies on record'), findsOneWidget);
    });

    testWidgets('nobody sees a card that is not theirs to see', (tester) async {
      useScreen(tester, Screens.phone);
      final school = demoSchool();
      final other = school.directory
          .studentsIn('8B')
          .firstWhere((s) => s.id != Cast.maya);
      for (final (role, arg, says) in [
        (Role.parent, other.id, 'Student not found'),
        (Role.student, other.id, 'Student not found'),
        (Role.parent, 'nothing-here', 'Student not found'),
        (Role.teacher, other.id, 'Nothing to show here'),
        (Role.frontDesk, 'nothing-here', 'Student not found'),
      ]) {
        school.session.signInAs(Cast.demoFor[role]!);
        await tester.pumpWidget(const SizedBox());
        await pumpPage(tester, school, _page(Feature.health, arg), role: role);
        await settle(tester);
        expect(find.text(says), findsOneWidget);
        expect(find.text('Blood group'), findsNothing);
      }
      // The front desk may open anyone's.
      await tester.pumpWidget(const SizedBox());
      await pumpPage(
        tester,
        school,
        _page(Feature.health, other.id),
        role: Role.frontDesk,
      );
      await settle(tester);
      expect(find.text('Blood group'), findsOneWidget);
    });
  });

  group('time off', () {
    testWidgets('a parent asks, is told what is missing, and can withdraw', (
      tester,
    ) async {
      useScreen(tester, const Size(390, 1500));
      final school = demoSchool();
      await pumpPage(tester, school, _page(Feature.leave), role: Role.parent);
      await settle(tester);
      await _tap(tester, find.text('Ask for time off'), wait: 1300);
      await _tap(tester, find.text('Ask for 1 day off'));
      expect(find.text('Choose what it is for.'), findsOneWidget);
      expect(find.textContaining('Write a few words, so'), findsOneWidget);

      await _tap(tester, find.text('Family'));
      // The later day first. The earlier one still becomes the start.
      await _tap(tester, find.text('24').first);
      await _tap(tester, find.text('19').first);
      expect(find.text('4 school days'), findsOneWidget);
      expect(find.text('Ask for 4 days off'), findsOneWidget);
      await _write(
        tester,
        find.byType(TextField).last,
        'My sister\u2019s wedding.',
      );
      await shot(tester, 'leave-form-filled');
      await _tap(tester, find.text('Ask for 4 days off'), wait: 1500);

      final request = school.leave.madeBy(Cast.anita).first;
      expect(request.personId, Cast.maya);
      expect(request.from, DateTime(2026, 3, 19));
      expect(request.to, DateTime(2026, 3, 24));
      expect(request.approverId, Cast.okafor);
      expect(find.text('Waiting for a reply'), findsWidgets);
      expect(find.text('With Mr Okafor'), findsOneWidget);
      expect(
        school.inbox.forPerson(Cast.okafor).first.link,
        'leave:${request.id}',
      );
      await shot(tester, 'leave-waiting');

      await _tap(tester, find.text('Withdraw this request'), wait: 900);
      await _tap(tester, find.text('Keep it'), wait: 900);
      expect(school.leave.request(request.id), isNotNull);
      await _tap(tester, find.text('Withdraw this request'), wait: 900);
      await _tap(tester, find.text('Withdraw'), wait: 1500);
      expect(school.leave.request(request.id), isNull);
      expect(find.text('Time off'), findsWidgets);
    });

    testWidgets('the same days cannot be asked for twice', (tester) async {
      useScreen(tester, const Size(390, 1500));
      final school = demoSchool();
      school.leave.apply(
        personId: Cast.maya,
        requestedBy: Cast.anita,
        kind: LeaveKind.medical,
        from: DateTime(2026, 3, 18),
        to: DateTime(2026, 3, 18),
        reason: 'Dentist',
      );
      await pumpPage(tester, school, _page(Feature.leave), role: Role.parent);
      await settle(tester);
      await _tap(tester, find.text('Ask for time off'), wait: 1300);
      await _tap(tester, find.text('Family'));
      await _tap(tester, find.text('18').first);
      await _tap(tester, find.text('19').first);
      await _write(tester, find.byType(TextField).last, 'Visiting family');
      await _tap(tester, find.text('Ask for 2 days off'));
      expect(
        find.textContaining('You have already asked for Wednesday 18 March.'),
        findsOneWidget,
      );
      expect(school.leave.madeBy(Cast.anita), hasLength(2));
      await shot(tester, 'leave-clash');
    });

    testWidgets('staff ask for themselves and the principal decides', (
      tester,
    ) async {
      useScreen(tester, const Size(390, 1500));
      final school = demoSchool();
      await pumpPage(tester, school, _page(Feature.leave), role: Role.teacher);
      await settle(tester);
      await _tap(tester, find.text('Ask for time off'), wait: 1300);
      await _tap(tester, find.text('Personal'));
      await _tap(tester, find.text('20').first);
      await _write(tester, find.byType(TextField).last, 'Moving house');
      await _tap(tester, find.text('Ask for 1 day off'), wait: 1500);
      final request = school.leave.madeBy(Cast.okafor).first;
      expect(request.personId, Cast.okafor);
      expect(request.approverId, Cast.cho);
      expect(school.leave.pendingFor(Cast.cho), contains(request));
    });

    testWidgets('a link to a request that is gone says so', (tester) async {
      useScreen(tester, Screens.phone);
      await pumpPage(
        tester,
        demoSchool(),
        _page(Feature.leave, 'nothing-here'),
        role: Role.parent,
      );
      await settle(tester);
      expect(find.text('That request is gone'), findsOneWidget);
    });
  });

  group('approvals', () {
    testWidgets('dragging a letter right stamps and approves it', (
      tester,
    ) async {
      useScreen(tester, Screens.phone);
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        _page(Feature.approvals),
        role: Role.teacher,
      );
      await settle(tester, 2600);
      expect(find.text('2 requests waiting'), findsOneWidget);
      final top = school.leave.request('leave-2')!;
      expect(find.text('Ayaan Morales'), findsOneWidget);
      await shot(tester, 'pile-0-rest');

      final letter = find.byType(LeaveLetter).last;
      final hand = await tester.startGesture(tester.getCenter(letter));
      for (var i = 0; i < 6; i++) {
        await hand.moveBy(const Offset(12, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await shot(tester, 'pile-1-pulled');
      for (var i = 0; i < 8; i++) {
        await hand.moveBy(const Offset(12, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await shot(tester, 'pile-2-past');
      await hand.up();
      await tester.pump();
      await _frames(tester, 'pile-3', [150, 300, 550, 700, 900, 1500]);

      expect(school.leave.request(top.id)!.status, LeaveStatus.approved);
      expect(school.attendance.isExcused(top.personId, top.from), isTrue);
      expect(find.text('1 request waiting'), findsOneWidget);
      expect(find.text('Approved for Ayaan Morales.'), findsOneWidget);
      expect(find.byType(LeaveLetter), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a short pull goes back and decides nothing', (tester) async {
      useScreen(tester, Screens.phone);
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        _page(Feature.approvals),
        role: Role.teacher,
      );
      await settle(tester, 2600);
      final letter = find.byType(LeaveLetter).last;
      final before = tester.getCenter(letter);
      await tester.timedDrag(
        letter,
        const Offset(60, 0),
        const Duration(milliseconds: 600),
      );
      await settle(tester, 1200);
      expect(school.leave.pendingFor(Cast.okafor), hasLength(2));
      expect((tester.getCenter(letter) - before).distance, lessThan(1.5));
    });

    testWidgets('declining offers a reason, which the parent then reads', (
      tester,
    ) async {
      useScreen(tester, Screens.phone);
      final school = demoSchool();
      school.leave.apply(
        personId: Cast.maya,
        requestedBy: Cast.anita,
        kind: LeaveKind.family,
        from: DateTime(2026, 3, 19),
        to: DateTime(2026, 3, 20),
        reason: 'A long weekend away.',
      );
      final id = school.leave.madeBy(Cast.anita).first.id;
      await pumpPage(
        tester,
        school,
        _page(Feature.approvals, id),
        role: Role.teacher,
      );
      await settle(tester, 2600);
      // The one from the link lies on top.
      expect(find.text('Maya Fernandes'), findsOneWidget);
      await _tap(tester, find.text('Decline'), wait: 1100);
      await shot(tester, 'decline-sheet');
      await _tap(tester, find.text('Keep it waiting'), wait: 900);
      expect(school.leave.request(id)!.status, LeaveStatus.pending);

      await _tap(tester, find.text('Decline'), wait: 1100);
      await _tap(tester, find.text('There are exams that week'));
      await tester.tap(find.text('Decline').last);
      await tester.pump();
      await _frames(tester, 'pile-no', [500, 700, 850, 1100]);
      await settle(tester, 1200);
      expect(school.leave.request(id)!.status, LeaveStatus.declined);
      expect(find.text('2 requests waiting'), findsOneWidget);

      school.session.signInAs(Cast.anita);
      await tester.pumpWidget(const SizedBox());
      await pumpPage(
        tester,
        school,
        _page(Feature.leave, id),
        role: Role.parent,
      );
      await settle(tester);
      expect(find.text('Not approved'), findsWidgets);
      expect(find.text('DECLINED'), findsOneWidget);
      expect(find.text('There are exams that week'), findsOneWidget);
      expect(find.text('Message Mr Okafor'), findsOneWidget);
      await shot(tester, 'leave-declined');
    });

    testWidgets('the principal sees what needs cover, and approving opens it', (
      tester,
    ) async {
      useScreen(tester, const Size(390, 1100));
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        _page(Feature.approvals, 'leave-3'),
        role: Role.admin,
      );
      await settle(tester, 2600);
      expect(find.text('5 lessons will need cover'), findsOneWidget);
      final covers = school.timetable.covers.length;
      await _tap(tester, find.text('Approve'), wait: 2200);
      expect(school.leave.request('leave-3')!.status, LeaveStatus.approved);
      expect(school.timetable.covers, hasLength(covers + 5));
      await _tap(tester, find.text('Approve'), wait: 2200);
      expect(find.text('All answered'), findsOneWidget);
      expect(find.text('Approve'), findsNothing);
      await shot(tester, 'approvals-empty');
    });

    testWidgets('with motion off the buttons say what they did', (
      tester,
    ) async {
      useScreen(tester, Screens.phone);
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        _page(Feature.approvals),
        role: Role.teacher,
        calm: true,
      );
      await settle(tester, 300);
      await tester.tap(find.text('Approve'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Approved for Ayaan Morales.'), findsOneWidget);
      final letter = find.byType(LeaveLetter);
      expect(letter, findsOneWidget);
      // The next letter is in its place at once. Only the pause that keeps a
      // second tap off it is still running.
      final place = tester.getRect(letter);
      await tester.pump(const Duration(milliseconds: 750));
      expect(tester.getRect(letter), place);
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('links to a decided request, and to one that is gone', (
      tester,
    ) async {
      useScreen(tester, Screens.phone);
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        _page(Feature.approvals, 'leave-5'),
        role: Role.admin,
      );
      await settle(tester);
      expect(find.text('You approved this'), findsWidgets);
      expect(find.text('Rest up. We have it covered.'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await pumpPage(
        tester,
        school,
        _page(Feature.approvals, 'nothing-here'),
        role: Role.admin,
      );
      await settle(tester);
      expect(find.text('That request is not here any more'), findsOneWidget);
    });
  });
}
