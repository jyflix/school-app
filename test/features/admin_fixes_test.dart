import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/feature.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/admin/admin.dart';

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
  testWidgets('large text on a small phone', (tester) async {
    for (final b in Brightness.values) {
      final s = demoSchool();
      s.directory.setActive(Cast.whitlock, active: false);
      s.timetable.realignCovers();
      for (final f in [
        Feature.today,
        Feature.cover,
        Feature.school,
        Feature.canteen,
      ]) {
        await open(
          tester,
          s,
          f,
          size: const Size(320, 1700),
          textScale: 1.6,
          brightness: b,
        );
        await shot(tester, 'big-${f.name}-${b.name}');
      }
      expect(tester.takeException(), isNull);
    }
  });
}
