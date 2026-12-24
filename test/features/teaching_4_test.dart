import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/teaching/classroom_door.dart';
import 'package:school_app/features/teaching/register_room.dart';
import 'package:school_app/features/teaching/student_place.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<School> open(
    WidgetTester tester,
    Feature feature,
    String? arg, {
    School? school,
    Role role = Role.teacher,
    Size size = const Size(390, 2600),
    Brightness brightness = Brightness.light,
  }) async {
    final s = school ?? demoSchool();
    useScreen(tester, size);
    await pumpPage(
      tester,
      s,
      appPages.build(feature, arg),
      role: role,
      brightness: brightness,
    );
    await settle(tester);
    return s;
  }

  group('classes', () {
    testWidgets('own class first, then whoever is next; one light on', (
      tester,
    ) async {
      await open(tester, Feature.classes, null);
      final doors = tester.widgetList<ClassroomDoor>(
        find.byType(ClassroomDoor),
      );
      expect([for (final d in doors) d.label], ['8B', '8A', '7A', '7B']);
      expect([for (final d in doors) d.lit], [true, false, false, false]);
      expect(find.text('Now, until 10:55 am'), findsOneWidget);
      await tester.tap(find.text('Grade 7A'));
      await settle(tester);
      expect(find.text('Search 20 students'), findsOneWidget);
    });

    testWidgets('a class page shows who is missing and what is out', (
      tester,
    ) async {
      final s = demoSchool();
      s.attendance.take(
        classId: '8B',
        date: tuesday,
        by: Cast.okafor,
        marks: {
          ...s.attendance.suggested('8B', tuesday),
          'stu-136': AttendanceMark.late,
          'stu-137': AttendanceMark.absent,
        },
      );
      await open(tester, Feature.classes, '8B', school: s);
      await shot(tester, 'class-page');
      expect(find.text('Late: Kofi'), findsOneWidget);
      expect(find.text('Absent: Nina'), findsOneWidget);
      expect(find.text('Photosynthesis lab write-up'), findsOneWidget);
      expect(find.text('Allergic to eggs'), findsOneWidget);
    });

    testWidgets('search narrows the students, and a tap opens one', (
      tester,
    ) async {
      await open(tester, Feature.classes, '8B');
      await tester.enterText(find.byType(TextField), 'maya');
      await settle(tester, 400);
      expect(find.text('Kofi Mbatha'), findsNothing);
      await tester.tap(find.text('Maya Fernandes'));
      await settle(tester);
      expect(find.byType(StudentBanner), findsOneWidget);
    });

    testWidgets('a search that finds nobody says so', (tester) async {
      await open(tester, Feature.classes, '8B');
      await tester.enterText(find.byType(TextField), 'zzz');
      await settle(tester, 400);
      expect(find.text('No student called "zzz"'), findsOneWidget);
    });

    testWidgets('its buttons open the register, gradebook and merits', (
      tester,
    ) async {
      await open(tester, Feature.classes, '7A');
      await tester.tap(find.text('Take the register'));
      await settle(tester);
      expect(find.byType(RegisterRoom), findsOneWidget);
      await tester.tap(roundButton('Back'));
      await settle(tester, 900);
      await tester.tap(find.text('Open the gradebook'));
      await settle(tester);
      expect(find.text('Enter marks for 7A'), findsOneWidget);
      await tester.tap(roundButton('Back'));
      await settle(tester, 900);
      await tester.tap(find.text('Give merits'));
      await settle(tester);
      expect(find.text('Who is it for?'), findsOneWidget);
    });

    testWidgets('a class someone only covers has a register, not a gradebook', (
      tester,
    ) async {
      final s = demoSchool();
      final cover = s.timetable.covers.firstWhere((c) => !c.isAssigned);
      final stranger = s.timetable
          .freeTeachers(tuesday, cover.slot)
          .firstWhere(
            (t) => s.timetable
                .teachingLoad(t.id)
                .every((l) => l.classId != cover.classId),
          );
      s.timetable.assignCover(cover.id, stranger.id);
      s.session.signInAs(stranger.id);
      await open(tester, Feature.classes, cover.classId, school: s);
      expect(find.text('Take the register'), findsOneWidget);
      expect(find.text('Give merits'), findsOneWidget);
      expect(find.text('Open the gradebook'), findsNothing);
      expect(find.text('Set homework'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('a student profile', () {
    for (final (role, seesWork) in [
      (Role.teacher, true),
      (Role.admin, true),
      (Role.accountant, false),
      (Role.librarian, false),
      (Role.driver, false),
      (Role.frontDesk, false),
    ]) {
      testWidgets('${role.name} ${seesWork ? 'sees' : 'does not see'} results '
          'and homework, and nobody sees moods', (tester) async {
        final s = await open(
          tester,
          Feature.studentProfile,
          Cast.maya,
          role: role,
        );
        expect(tester.takeException(), isNull);
        final work = seesWork ? findsOneWidget : findsNothing;
        expect(find.text('Latest results'), work);
        expect(find.text('Homework to hand in'), work);
        expect(find.text('Give merits'), work);
        expect(find.text('Family'), findsOneWidget);
        expect(find.text('Anita Fernandes'), findsOneWidget);
        expect(find.text('Attendance this term'), findsOneWidget);
        expect(find.textContaining('North'), findsWidgets);
        expect(
          find.textContaining(RegExp('mood', caseSensitive: false)),
          findsNothing,
        );
        // Blood group is for the office alone.
        expect(
          find.text(s.directory.student(Cast.maya).bloodGroup),
          role == Role.admin || role == Role.frontDesk
              ? findsOneWidget
              : findsNothing,
        );
      });
    }

    testWidgets('leads with where the student is', (tester) async {
      await open(tester, Feature.studentProfile, Cast.maya);
      await shot(tester, 'profile-light');
      expect(find.text('Lab 2 with Mr Okafor'), findsOneWidget);
    });

    testWidgets('in the dark', (tester) async {
      await open(
        tester,
        Feature.studentProfile,
        Cast.maya,
        brightness: Brightness.dark,
      );
      await shot(tester, 'profile-dark');
      expect(tester.takeException(), isNull);
    });

    testWidgets('puts the sick bay, a gate pass and allergies first', (
      tester,
    ) async {
      final s = demoSchool();
      for (final (id, says) in [
        ('stu-010', 'In the sick bay'),
        (
          'stu-080',
          'Leaves at 11:30 am. With Joan Ahmed, aunt. Dentist at noon.',
        ),
        ('stu-145', 'Allergic to eggs'),
      ]) {
        useScreen(tester, const Size(390, 1600));
        await pumpPage(
          tester,
          s,
          KeyedSubtree(
            key: ValueKey(id),
            child: appPages.build(Feature.studentProfile, id),
          ),
          role: Role.frontDesk,
        );
        await settle(tester);
        await shot(tester, 'profile-$id');
        expect(find.text(says), findsOneWidget);
      }
    });

    testWidgets('says when they have been marked absent', (tester) async {
      final s = demoSchool();
      s.attendance.take(
        classId: '8B',
        date: tuesday,
        by: Cast.okafor,
        marks: {
          ...s.attendance.suggested('8B', tuesday),
          Cast.maya: AttendanceMark.absent,
        },
      );
      await open(tester, Feature.studentProfile, Cast.maya, school: s);
      expect(find.text('Absent'), findsOneWidget);
      expect(
        find.text('Register taken by Mr Okafor at 10:24 am'),
        findsOneWidget,
      );
    });

    testWidgets('writes to the family and gives merits', (tester) async {
      final s = demoSchool();
      s.session.signInAs(Cast.nowak);
      await open(tester, Feature.studentProfile, 'stu-145', school: s);
      final irene = s.directory.guardiansOf('stu-145').first;
      final before = s.chat.threadsFor(Cast.nowak).length;
      await tester.tap(find.text('Chat'));
      await settle(tester, 900);
      expect(
        s.chat
            .threadsFor(Cast.nowak)
            .any((t) => s.chat.partner(t, Cast.nowak)?.id == irene.id),
        isTrue,
      );
      expect(s.chat.threadsFor(Cast.nowak).length, before + 1);
    });

    testWidgets('gives merits to the student it shows', (tester) async {
      await open(tester, Feature.studentProfile, Cast.maya);
      await tester.tap(find.text('Give merits'));
      await settle(tester);
      expect(find.text('For Maya'), findsOneWidget);
    });

    testWidgets('a wrong link can still find the right student', (
      tester,
    ) async {
      await open(
        tester,
        Feature.studentProfile,
        'nope',
        size: const Size(390, 1200),
      );
      await tester.tap(find.text('Find a student'));
      await settle(tester, 900);
      await tester.enterText(find.byType(TextField), 'lena park');
      await settle(tester, 400);
      await tester.tap(find.text('Lena Park'));
      await settle(tester);
      expect(find.text('Allergic to eggs'), findsOneWidget);
    });

    testWidgets('knows when school is out', (tester) async {
      for (final at in [
        DateTime(2026, 3, 17, 6, 30),
        DateTime(2026, 3, 17, 12, 5),
        DateTime(2026, 3, 17, 18),
        DateTime(2026, 3, 21, 11),
      ]) {
        useScreen(tester, Screens.phone);
        await pumpPage(
          tester,
          demoSchool(at),
          KeyedSubtree(
            key: ValueKey(at),
            child: appPages.build(Feature.studentProfile, Cast.maya),
          ),
          role: Role.teacher,
        );
        await settle(tester);
        await shot(tester, 'profile-at-${at.day}-${at.hour}');
        expect(tester.takeException(), isNull);
        expect(find.byType(StudentBanner), findsOneWidget);
      }
    });
  });
}
