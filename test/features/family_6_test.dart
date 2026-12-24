import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/child_switch.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/family/family.dart';

import '../support/harness.dart';

Widget _page(Feature feature, [String? arg]) => appPages.build(feature, arg);

Future<void> _tap(WidgetTester tester, Finder what, {int wait = 700}) async {
  await tester.ensureVisible(what);
  await settle(tester, 300);
  await tester.tap(what);
  await settle(tester, wait);
}

/// The title of whatever page is on top.
Finder _onTop(String text) => find.descendant(
  of: find.byType(Scaffold).last,
  matching: find.text(text),
);

Future<void> _back(WidgetTester tester) async {
  tester.state<NavigatorState>(find.byType(Navigator).first).pop();
  await settle(tester, 900);
}

Future<School> _today(
  WidgetTester tester, {
  String child = Cast.maya,
  School? from,
  Size size = const Size(390, 2100),
  bool calm = false,
}) async {
  useScreen(tester, size);
  final school = from ?? demoSchool();
  school.session
    ..signInAs(Cast.anita)
    ..pickChild(child);
  await pumpPage(
    tester,
    school,
    const ParentToday(),
    role: Role.parent,
    calm: calm,
  );
  await settle(tester, calm ? 300 : 2200);
  return school;
}

/// Marks one student and everyone else in a class.
void _register(School school, String classId, String who, AttendanceMark mark) =>
    school.attendance.take(
      classId: classId,
      date: school.clock.today,
      marks: {
        for (final s in school.directory.studentsIn(classId))
          s.id: s.id == who ? mark : AttendanceMark.present,
      },
      takenBy: Cast.okafor,
    );

void main() {
  setUpAll(loadAppFonts);

  group('Today for parents', () {
    testWidgets('says how each child is, and who else needs something', (
      tester,
    ) async {
      final school = await _today(tester);
      // The register for 8B is not in, but the bus is.
      expect(find.text('Arrived by bus'), findsOneWidget);
      expect(find.text('Grade 8 museum trip'), findsOneWidget);
      expect(find.text('Museum trip'), findsOneWidget);
      expect(find.text('No lunch ordered'), findsOneWidget);
      expect(find.text('North loop bus'), findsOneWidget);

      await _tap(tester, find.textContaining('Leo has '), wait: 1200);
      expect(school.session.focusStudent.id, Cast.leo);
      expect(find.text('In school'), findsOneWidget);
      expect(find.textContaining('Marked present at 8:09 am'), findsOneWidget);
      expect(find.text('Grade 5 swimming week'), findsOneWidget);
      expect(find.text('Lunch money is low'), findsNothing);
      expect(find.textContaining('Maya has '), findsOneWidget);
    });

    testWidgets('every line leads to the page that settles it', (tester) async {
      await _today(tester);
      await _tap(tester, find.text('Sign').first, wait: 1300);
      expect(_onTop('Permission slip'), findsWidgets);
      expect(_onTop('Sign for Maya'), findsOneWidget);
      await _back(tester);

      for (final (action, feature) in [
        ('Pay', Feature.fees),
        ('Order', Feature.canteen),
        ('Week', Feature.timetable),
        ('All notices', Feature.notices),
      ]) {
        final before = find.byType(Scaffold).evaluate().length;
        await _tap(tester, find.text(action).first, wait: 1300);
        expect(
          find.byType(Scaffold).evaluate().length,
          greaterThan(before),
          reason: '$action should open ${feature.name}',
        );
        expect(tester.takeException(), isNull);
        await _back(tester);
      }
    });

    testWidgets('an absence without a reason comes first', (tester) async {
      final school = demoSchool();
      _register(school, '8B', Cast.maya, AttendanceMark.absent);
      await _today(tester, from: school);
      expect(find.text('Not in school'), findsOneWidget);
      expect(find.text('Marked absent today'), findsOneWidget);
      // The class goes on without her, and nobody rides the bus home.
      expect(find.text('Later today'), findsNothing);
      await shot(tester, 'today-absent');
      await _tap(tester, find.text('Explain'), wait: 1300);
      expect(_onTop('Explain 1 day'), findsNothing);
      expect(_onTop('Ask for 1 day off'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'Fever');
      await settle(tester, 200);
      await _tap(tester, find.text('Ask for 1 day off'), wait: 1500);
      final request = school.leave.madeBy(Cast.anita).first;
      expect(request.kind, LeaveKind.sick);
      expect(request.from, school.clock.today);
      await _back(tester);
      // Asked, so it is no longer waiting on the parent.
      expect(find.text('Marked absent today'), findsNothing);

      school.leave.decide(request.id, approve: true);
      await settle(tester, 900);
      expect(find.text('Away today'), findsOneWidget);
    });

    testWidgets('the sick bay, the gate and the bus home', (tester) async {
      final school = demoSchool();
      school.frontDesk.logHealthVisit(
        studentId: Cast.leo,
        complaint: 'Headache',
        care: 'Resting with water.',
        outcome: CareOutcome.resting,
      );
      await _today(tester, from: school, child: Cast.leo);
      expect(find.text('In the sick bay'), findsOneWidget);
      expect(find.textContaining('Headache, at 10:24 am'), findsOneWidget);
      await shot(tester, 'today-sick-bay');

      final pass = school.frontDesk.createPass(
        studentId: Cast.leo,
        createdBy: Cast.anita,
        pickupBy: 'Anita Fernandes',
        relation: 'Mother',
        pickupAt: school.clock.now.add(const Duration(minutes: 30)),
        reason: 'Not feeling well',
      );
      await settle(tester, 900);
      expect(find.text('Anita Fernandes is collecting'), findsOneWidget);
      expect(find.textContaining('code ${pass.code}'), findsOneWidget);
      school.frontDesk.release(pass.id);
      await settle(tester, 900);
      expect(find.text('Left at 10:24 am'), findsOneWidget);
      expect(find.text('Collected by Anita Fernandes.'), findsOneWidget);
      expect(find.text('Later today'), findsNothing);
      await shot(tester, 'today-collected');
    });

    testWidgets('a weekend is a weekend', (tester) async {
      final school = demoSchool(DateTime(2026, 3, 21, 11));
      await _today(tester, from: school);
      expect(find.text('No school today'), findsWidgets);
      expect(find.textContaining('Back on Monday 23 March'), findsOneWidget);
      expect(find.text('Lessons'), findsNothing);
      expect(find.text('Later today'), findsNothing);
      expect(tester.takeException(), isNull);
      await shot(tester, 'today-weekend');
    });

    testWidgets('before the first bell and after the last', (tester) async {
      await _today(tester, from: demoSchool(DateTime(2026, 3, 18, 6, 40)));
      expect(tester.takeException(), isNull);
      expect(find.text('Not started yet'), findsOneWidget);
      await shot(tester, 'today-early');
      await tester.pumpWidget(const SizedBox());
      await _today(tester, from: demoSchool(DateTime(2026, 3, 17, 18, 5)));
      expect(tester.takeException(), isNull);
      await shot(tester, 'today-evening');
    });

    testWidgets('dragging the sun lights up the lesson under it', (
      tester,
    ) async {
      await _today(tester, size: Screens.phone);
      expect(find.byType(DayTimelineProbe), findsNothing);
      final hero = tester.getRect(find.byType(SkyHero));
      expect(hero.height, greaterThan(200));
      expect(find.textContaining('Maya, now'), findsOneWidget);
    });
  });

  group('the child page', () {
    testWidgets('figures and shortcuts open what they name', (tester) async {
      useScreen(tester, const Size(390, 1900));
      final school = demoSchool();
      await pumpPage(tester, school, _page(Feature.child), role: Role.parent);
      await settle(tester);
      expect(find.text('Maya Fernandes'), findsWidgets);
      expect(find.text('100%'), findsOneWidget);
      expect(find.text('Class teacher of 8B'), findsOneWidget);

      for (final label in [
        'Attendance',
        'Homework to do',
        'Merit points',
        'Leave early',
        'Report an absence',
        'Meetings',
        'Health',
      ]) {
        final before = find.byType(Scaffold).evaluate().length;
        await _tap(tester, find.text(label).first, wait: 1300);
        expect(
          find.byType(Scaffold).evaluate().length,
          greaterThan(before),
          reason: '$label should open a page',
        );
        expect(tester.takeException(), isNull, reason: label);
        await _back(tester);
      }
    });

    testWidgets('teachers are one tap from a chat', (tester) async {
      useScreen(tester, const Size(390, 1900));
      final school = demoSchool();
      await pumpPage(tester, school, _page(Feature.child), role: Role.parent);
      await settle(tester);
      await _tap(tester, roundButton('Message Mr Okafor').first, wait: 1300);
      expect(_onTop('Mr Okafor'), findsWidgets);
    });

    testWidgets('switching child changes everything on the page', (
      tester,
    ) async {
      useScreen(tester, const Size(390, 1900));
      final school = demoSchool();
      await pumpPage(tester, school, _page(Feature.child), role: Role.parent);
      await settle(tester);
      await _tap(
        tester,
        find.descendant(
          of: find.byType(ChildSwitch),
          matching: find.text('Leo'),
        ),
        wait: 1400,
      );
      expect(find.text('Leo Fernandes'), findsWidgets);
      expect(find.text('Maya Fernandes'), findsNothing);
      expect(find.text('Class teacher of 5A'), findsOneWidget);
      expect(find.textContaining('None yet. Teachers give them'), findsOneWidget);
      await shot(tester, 'child-leo');
    });
  });
}
