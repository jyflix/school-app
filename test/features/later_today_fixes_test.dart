import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/family/family_bits.dart';

import '../support/harness.dart';

/// A time in the week of Tuesday 17 March 2026.
DateTime at(int hour, int minute, {int day = 17}) =>
    DateTime(2026, 3, day, hour, minute);

/// What stands under "Later today" for a reader, top to bottom.
Future<List<String>> later(
  WidgetTester tester,
  School school, {
  Role role = Role.parent,
}) async {
  useScreen(tester, const Size(390, 2400));
  if (school.session.isSignedIn) school.session.signOut();
  await pumpPage(
    tester,
    school,
    KeyedSubtree(key: UniqueKey(), child: appPages.build(Feature.today)),
    role: role,
  );
  await settle(tester);
  expect(tester.takeException(), isNull);
  return [
    for (final row
        in find
            .descendant(
              of: find.widgetWithText(Section, 'Later today'),
              matching: find.byWidgetPredicate(
                (w) => w is RowTile || w is ActionRow,
              ),
            )
            .evaluate())
      switch (row.widget) {
        RowTile(:final title) => title,
        ActionRow(:final title) => title,
        _ => '',
      },
  ];
}

void main() {
  setUpAll(loadAppFonts);

  group('Later today, for a student and for their parents,', () {
    testWidgets('leaves out what is over', (tester) async {
      final (s, forward) = tickingSchool(at(10, 24, day: 18));
      final today = s.clock.today;
      final dish = s.canteen
          .menuOn(today)
          .firstWhere((d) => s.canteen.conflicts(d, Cast.maya).isEmpty);
      s.canteen.order(Cast.maya, today, [dish.id]);
      final debate = s.community.clubs.firstWhere((c) => c.name == 'Debate');
      s.community.toggleClub(debate.id, Cast.maya, by: Cast.maya);

      for (final (minutes, left) in [
        (0, [dish.name, 'Debate', 'Eco garden', 'North loop bus']),
        // 12:10: lunch is still on, and Debate began at 12:00.
        (106, [dish.name, 'Eco garden', 'North loop bus']),
        // 2:10 pm.
        (120, ['Eco garden', 'North loop bus']),
        // 3:00 pm: the bus reaches the stop at 3:12.
        (50, ['North loop bus']),
        // 6:30 pm.
        (210, <String>[]),
      ]) {
        forward(Duration(minutes: minutes));
        for (final role in [Role.student, Role.parent]) {
          expect(
            await later(tester, s, role: role),
            left,
            reason: '${role.name} at ${s.clock.now}',
          );
        }
      }
    });

    testWidgets('leaves out what comes after an early pick-up', (tester) async {
      final s = demoSchool();
      s.frontDesk.createPass(
        studentId: Cast.maya,
        createdBy: Cast.anita,
        pickupBy: 'Anita Fernandes',
        relation: 'Mother',
        pickupAt: at(11, 0),
        reason: 'Dentist',
      );
      expect(await later(tester, s), ['Anita Fernandes is collecting']);
      // The day path does not promise lunch either.
      expect(find.text('Lunch'), findsNothing);
      // A student reads it at the top of the page.
      expect(await later(tester, s, role: Role.student), isEmpty);
      expect(find.text('Leaving at 11:00 am'), findsOneWidget);
    });

    testWidgets('has nothing for a day off', (tester) async {
      final s = demoSchool();
      s.leave.apply(
        personId: Cast.maya,
        requestedBy: Cast.anita,
        kind: LeaveKind.sick,
        from: at(0, 0),
        to: at(0, 0),
        reason: 'Fever',
      );
      s.leave.decide(s.leave.madeBy(Cast.anita).first.id, approve: true);
      expect(await later(tester, s), isEmpty);
      expect(await later(tester, s, role: Role.student), isEmpty);
    });

    testWidgets('offers lunch only while orders are open', (tester) async {
      for (final role in [Role.student, Role.parent]) {
        expect(await later(tester, demoSchool(at(11, 39)), role: role), [
          'No lunch ordered',
          'North loop bus',
        ]);
        expect(await later(tester, demoSchool(at(11, 40)), role: role), [
          'North loop bus',
        ]);
      }
    });

    testWidgets('keeps a bus that is late, until none will come', (
      tester,
    ) async {
      for (final role in [Role.student, Role.parent]) {
        await later(tester, demoSchool(at(15, 30)), role: role);
        expect(find.text('Was due at Lakeside at 3:12 pm'), findsOneWidget);
        expect(
          await later(tester, demoSchool(at(17, 30)), role: role),
          isEmpty,
        );
      }
    });
  });

  group('a meeting with a teacher', () {
    /// A school on Tuesday 24 March, where Anita meets Ms Diallo at 4:20 pm
    /// about Leo, and now Mr Okafor at 4:30 pm about Maya.
    (School, void Function(Duration)) onTheDay() {
      final (s, forward) = tickingSchool();
      final slot = s.family
          .slots(teacherId: Cast.okafor)
          .firstWhere((x) => x.startsAt == at(16, 30, day: 24));
      expect(
        s.family.book(slot.id, guardianId: Cast.anita, studentId: Cast.maya),
        isTrue,
      );
      forward(at(13, 0, day: 24).difference(at(10, 24)));
      return (s, forward);
    }

    testWidgets('is on Today when its day comes, until it is over', (
      tester,
    ) async {
      final (s, forward) = onTheDay();
      expect(await later(tester, s), [
        'North loop bus',
        'Meeting with Ms Diallo',
        'Meeting with Mr Okafor',
      ]);
      expect(find.text('4:20 pm, about Leo'), findsOneWidget);
      expect(find.text('4:30 pm, about Maya'), findsOneWidget);
      // It is the parent's, not the child's.
      expect(await later(tester, s, role: Role.student), ['North loop bus']);

      // It is there whichever child is picked, and when nobody is in school.
      s.session
        ..signOut()
        ..signInAs(Cast.anita)
        ..pickChild(Cast.leo);
      s.frontDesk.logHealthVisit(
        studentId: Cast.leo,
        complaint: 'Fever',
        care: 'Went home.',
        outcome: CareOutcome.sentHome,
      );
      useScreen(tester, const Size(390, 2400));
      await pumpPage(tester, s, appPages.build(Feature.today));
      await settle(tester);
      expect(find.textContaining('Sent home at'), findsOneWidget);
      expect(find.text('4:30 pm, about Maya'), findsOneWidget);
      await tester.tap(find.text('Meeting with Mr Okafor'));
      await settle(tester, 1300);
      expect(find.text('Your meetings'), findsOneWidget);

      forward(const Duration(hours: 3, minutes: 40));
      expect(await later(tester, s), isEmpty);
    });

    testWidgets('is in the calendar on its day', (tester) async {
      final (s, _) = onTheDay();
      useScreen(tester, Screens.phone);
      await pumpPage(
        tester,
        s,
        appPages.build(Feature.calendar),
        role: Role.parent,
      );
      await settle(tester);
      expect(find.text('Meeting with Mr Okafor'), findsOneWidget);
      expect(find.text('4:30 pm to 4:40 pm, about Maya'), findsOneWidget);
    });
  });

  testWidgets('the next first lesson says which day it is', (tester) async {
    for (final (time, day) in [
      (at(15, 0), 'Tomorrow'),
      // After school on Friday.
      (at(14, 50, day: 20), 'Monday'),
    ]) {
      for (final role in [Role.student, Role.parent]) {
        await later(tester, demoSchool(time), role: role);
        expect(
          find.textContaining(RegExp('^$day: .* at 8:20 am')),
          findsOneWidget,
          reason: '${role.name} at $time',
        );
      }
    }
    // The day before Monday.
    await later(tester, demoSchool(at(11, 0, day: 22)));
    expect(
      find.textContaining(RegExp('^Tomorrow: .* at 8:20 am')),
      findsOneWidget,
    );
  });

  testWidgets('homework that is late says when it was due', (tester) async {
    final (s, forward) = tickingSchool(at(16, 59));
    await later(tester, s);
    expect(find.text('Ratio word problems'), findsNothing);
    forward(const Duration(minutes: 91));
    s.clock.wake();
    await settle(tester, 300);
    expect(find.text('Ratio word problems'), findsOneWidget);
    expect(find.text('Homework, was due at 5:00 pm'), findsOneWidget);
  });
}
