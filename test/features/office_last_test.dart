import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/feature.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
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
    String off(School s, String person, String by) {
      s.leave.apply(
        personId: person,
        requestedBy: by,
        kind: LeaveKind.sick,
        from: wednesday,
        to: wednesday,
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
  });
}
