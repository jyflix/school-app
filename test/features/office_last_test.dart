import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/feature.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/money/bits.dart';
import 'package:school_app/features/progress/exam_overview.dart';

import '../support/harness.dart';
import '../support/page_steps.dart';

void main() {
  setUpAll(loadAppFonts);

  final wednesday = DateTime(2026, 3, 18);

  const looks = [
    ('light', Screens.phone, 1.0, Brightness.light),
    ('dark', Screens.phone, 1.0, Brightness.dark),
    ('small', Screens.small, 1.6, Brightness.light),
  ];

  /// Lets the time pass while a question is on the screen.
  Future<void> waitUntil(
    WidgetTester tester,
    School s,
    void Function(Duration) pass,
    DateTime then,
  ) async {
    pass(then.difference(s.clock.now));
    s.clock.wake();
    await settle(tester, 600);
  }

  testWidgets('a stand-in sees what they covered until the week is over', (
    tester,
  ) async {
    final (s, pass) = tickingSchool();
    s.leave.apply(
      personId: Cast.okafor,
      requestedBy: Cast.okafor,
      kind: LeaveKind.sick,
      from: dayOf(tuesday),
      to: DateTime(2026, 3, 20),
      reason: 'Flu',
    );
    s.leave.decide(s.leave.madeBy(Cast.okafor).first.id, approve: true);
    final hers = s.timetable.covers.firstWhere(
      (c) =>
          c.absentTeacherId == Cast.okafor &&
          s.timetable
              .freeTeachers(c.date, c.slot)
              .any((t) => t.id == Cast.diallo),
    );
    s.timetable.assignCover(hers.id, Cast.diallo);

    // Friday afternoon, then the weekend, then the week after.
    for (final (day, covered) in [
      (20, true),
      (21, true),
      (22, true),
      (23, false),
    ]) {
      await waitUntil(tester, s, pass, DateTime(2026, 3, day, 15));
      await openPage(tester, s, Feature.cover, as: Cast.diallo);
      expect(
        find.text('Covered this week'),
        covered ? findsOneWidget : findsNothing,
        reason: '$day March',
      );
      expect(
        find.text('Nothing to cover'),
        covered ? findsNothing : findsOneWidget,
        reason: '$day March',
      );
    }
  });

  group('an answer that comes too late', () {
    /// An exam that starts tomorrow at nine.
    String springCheck(School s) {
      s.exams.schedule(
        name: 'Spring check',
        startsOn: wednesday,
        startMinute: 9 * 60,
        minutes: 60,
        classIds: ['8B'],
      );
      return s.exams.exams.firstWhere((e) => e.name == 'Spring check').id;
    }

    for (final (tag, size, scale, brightness) in looks) {
      testWidgets('does not cancel an exam that has begun, $tag', (
        tester,
      ) async {
        final (s, pass) = tickingSchool();
        final id = springCheck(s);
        pass(DateTime(2026, 3, 18, 8, 55).difference(tuesday));
        await openPage(
          tester,
          s,
          Feature.exams,
          as: Cast.cho,
          size: size,
          textScale: scale,
          brightness: brightness,
        );
        await press(tester, find.text('Spring check'), 2200);
        await press(tester, button('Cancel this exam'));
        await waitUntil(tester, s, pass, DateTime(2026, 3, 18, 9, 2));
        await press(tester, button('Cancel this exam').last, 800);

        expect(s.exams.exams.map((e) => e.id), contains(id));
        expect(find.text('Spring check cancelled'), findsNothing);
        expect(find.textContaining('The first paper of'), findsOneWidget);
        // Still on its page, which offers neither change any more.
        expect(find.byType(ExamOverview), findsOneWidget);
        expect(button('Cancel this exam'), findsNothing);
        expect(button('Change the dates'), findsNothing);
        expect(tester.takeException(), isNull);
        await shot(tester, 'late-exam-$tag');
      });
    }

    testWidgets('does not move an exam that has begun', (tester) async {
      final (s, pass) = tickingSchool();
      final id = springCheck(s);
      pass(DateTime(2026, 3, 18, 8, 55).difference(tuesday));
      await openPage(tester, s, Feature.exams, as: Cast.cho);
      await press(tester, find.text('Spring check'), 2200);
      await press(tester, button('Change the dates'));
      await press(tester, find.text('Today').last);
      await chooseDay(tester, DateTime(2026, 4, 13));
      await press(tester, button('Change the dates').last);
      await waitUntil(tester, s, pass, DateTime(2026, 3, 18, 9, 2));
      await press(tester, button('Change the dates').last);
      expect(s.exams.exam(id).startsOn, wednesday);
      expect(find.byType(ExamOverview), findsOneWidget);
      expect(find.byIcon(Symbols.error_rounded), findsOneWidget);
      expect(find.textContaining('Too late'), findsOneWidget);
    });

    /// Time off tomorrow that has a yes.
    String off(School s, String person, String by, {int days = 1}) {
      s.leave.apply(
        personId: person,
        requestedBy: by,
        kind: LeaveKind.sick,
        from: wednesday,
        to: addDays(wednesday, days - 1),
        reason: 'A cold',
      );
      final id = s.leave.madeBy(by).first.id;
      s.leave.decide(id, approve: true);
      return id;
    }

    for (final (tag, size, scale, brightness) in looks) {
      testWidgets('does not cancel time off that has begun, $tag', (
        tester,
      ) async {
        final (s, pass) = tickingSchool();
        final id = off(s, Cast.maya, Cast.anita);
        pass(DateTime(2026, 3, 18, 7, 55).difference(tuesday));
        await openPage(
          tester,
          s,
          Feature.leave,
          as: Cast.anita,
          arg: id,
          size: size,
          textScale: scale,
          brightness: brightness,
        );
        await press(tester, button('Cancel this time off'));
        await waitUntil(tester, s, pass, DateTime(2026, 3, 18, 8, 1));
        await press(tester, button('Cancel this time off').last, 800);

        expect(s.leave.leaveOn(Cast.maya, wednesday), isNotNull);
        expect(find.text('Time off cancelled'), findsNothing);
        expect(find.textContaining('has begun'), findsOneWidget);
        // What they can still do is there instead.
        expect(button('Back early'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await shot(tester, 'late-leave-$tag');
      });
    }

    testWidgets('does not decline time off that has begun', (tester) async {
      final (s, pass) = tickingSchool();
      final id = off(s, Cast.okafor, Cast.okafor);
      pass(DateTime(2026, 3, 18, 7, 55).difference(tuesday));
      await openPage(tester, s, Feature.approvals, as: Cast.cho, arg: id);
      await press(tester, button('Decline after all'));
      await waitUntil(tester, s, pass, DateTime(2026, 3, 18, 8, 1));
      await press(tester, button('Decline'), 800);
      expect(s.leave.request(id)!.status, LeaveStatus.approved);
      expect(find.textContaining('has begun'), findsOneWidget);
    });

    testWidgets('does not bring anyone back once school is over', (
      tester,
    ) async {
      final (s, pass) = tickingSchool();
      final id = off(s, Cast.maya, Cast.anita);
      pass(DateTime(2026, 3, 18, 14, 38).difference(tuesday));
      await openPage(tester, s, Feature.leave, as: Cast.anita, arg: id);
      await press(tester, button('Back early'));
      await waitUntil(tester, s, pass, DateTime(2026, 3, 18, 14, 41));
      await press(tester, button('Back early').last, 800);
      expect(s.leave.request(id)!.backOn, isNull);
      expect(find.textContaining('Too late'), findsOneWidget);
    });

    testWidgets('names the day it was about, also a night later', (
      tester,
    ) async {
      final (s, pass) = tickingSchool();
      final id = off(s, Cast.maya, Cast.anita, days: 2);
      pass(DateTime(2026, 3, 18, 13).difference(tuesday));
      await openPage(tester, s, Feature.leave, as: Cast.anita, arg: id);
      await press(tester, button('Back early'));
      await chooseDay(tester, wednesday);
      expect(find.text('Back today?'), findsOneWidget);
      await waitUntil(tester, s, pass, DateTime(2026, 3, 19, 7));
      await press(tester, button('Back early').last, 800);
      expect(s.leave.request(id)!.backOn, isNull);
      expect(find.textContaining('today'), findsNothing);
      expect(find.textContaining('18 March.'), findsOneWidget);
    });
  });

  testWidgets('leaving again does not promise pay that has gone out', (
    tester,
  ) async {
    final s = demoSchool();
    s.directory.setActive(Cast.whitlock, active: false);
    s.finance.runPayroll(DateTime(2026, 3));
    s.directory.setActive(Cast.whitlock, active: true);
    await openPage(tester, s, Feature.people, arg: Cast.whitlock, as: Cast.cho);
    await press(tester, button('Mark as left'));
    expect(find.text('Mark Mr Whitlock as left?'), findsOne);
    expect(find.textContaining('has not gone out yet'), findsNothing);
    await press(tester, button('Mark as left').last);
    expect(s.finance.unpaidMonths(), isEmpty);
  });

  for (final (tag, size, scale, brightness) in looks) {
    testWidgets('someone back after all is paid the rest of the month, $tag', (
      tester,
    ) async {
      final s = demoSchool();
      final march = DateTime(2026, 3);
      final phone = Size(size.width, size == Screens.phone ? 1900 : 2900);
      Future<void> look(String who, Feature feature) => openPage(
        tester,
        s,
        feature,
        as: who,
        size: phone,
        textScale: scale,
        brightness: brightness,
      );
      s.directory.setActive(Cast.whitlock, active: false);
      s.finance.runPayroll(march);
      s.directory.setActive(Cast.whitlock, active: true);

      // He reads what he has had so far, and that there is more to come.
      await look(Cast.whitlock, Feature.payslips);
      expect(
        find.textContaining('The rest of March is not paid yet.'),
        findsOne,
      );
      await press(tester, find.text('See how it adds up'), 1200);
      expect(find.text('Gross pay, 17 of 31 days'), findsOne);
      await shot(tester, 'rest-his-$tag');

      await look(Cast.bell, Feature.payroll);
      expect(find.text('Still to pay 1 person'), findsOne);
      expect(find.text('Mr Whitlock'), findsOne);
      await shot(tester, 'rest-payroll-$tag');
      await press(tester, find.text('Mr Whitlock'));
      expect(find.text('Gross pay, 14 of 31 days'), findsOne);
      await shot(tester, 'rest-due-$tag');
      await tester.binding.handlePopRoute();
      await settle(tester, 900);

      tester.widget<MoneySlide>(find.byType(MoneySlide)).onDone!();
      await settle(tester, 2600);
      expect(find.text('Paid out to 20 people'), findsOne);
      expect(find.text('Mr Whitlock'), findsOne);
      await press(tester, find.text('Mr Whitlock'));
      expect(find.text('Gross pay'), findsOne);
      await shot(tester, 'rest-paid-$tag');
      expect(tester.takeException(), isNull);

      await look(Cast.whitlock, Feature.payslips);
      expect(find.textContaining('not paid yet'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
