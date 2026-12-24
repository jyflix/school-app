import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/teaching/register_bar.dart';
import 'package:school_app/features/teaching/register_board.dart';
import 'package:school_app/features/teaching/register_list.dart';
import 'package:school_app/features/teaching/register_room.dart';

import '../support/harness.dart';

void main() {
  final monday = DateTime(2026, 3, 16);
  const kofi = 'stu-136';
  const nina = 'stu-137';

  /// What this student's family has been told about the register today.
  List<String> told(School s, String studentId) => [
    for (final a in s.inbox.forPerson(
      s.directory.guardiansOf(studentId).first.id,
    ))
      if (a.kind == AlertKind.attendance && sameDay(a.at, tuesday)) a.title,
  ];

  /// How many students the foot of the register counts for a mark.
  int count(WidgetTester tester, AttendanceMark mark) => tester
      .widget<MarkTally>(find.byType(MarkTally))
      .marks
      .where((m) => m == mark)
      .length;

  Finder button(String label) => find.byWidgetPredicate(
    (w) => w is Pressable && w.label == label,
    description: 'button "$label"',
  );

  Future<School> open(
    WidgetTester tester, {
    String? classId = '8B',
    School? school,
    Size size = const Size(390, 1100),
    bool calm = false,
  }) async {
    final s = school ?? demoSchool();
    useScreen(tester, size);
    await pumpPage(
      tester,
      s,
      appPages.build(Feature.register, classId),
      role: Role.teacher,
      calm: calm,
    );
    await settle(tester);
    return s;
  }

  setUpAll(loadAppFonts);

  group('the store', () {
    test('says who will be told before a first register is saved', () {
      final s = demoSchool();
      final marks = {
        ...s.attendance.suggested('8B', tuesday),
        kofi: AttendanceMark.late,
        nina: AttendanceMark.absent,
      };
      expect(
        [for (final x in s.attendance.toTell('8B', tuesday, marks)) x.id],
        [kofi, nina],
      );
      final before = told(s, kofi).length;
      s.attendance.take(
        classId: '8B',
        date: tuesday,
        marks: marks,
        by: Cast.okafor,
      );
      expect(told(s, kofi), hasLength(before + 1));
      expect(s.attendance.toTell('8B', tuesday, marks), isEmpty);
    });

    test('a correction tells only the families whose mark changed', () {
      final s = demoSchool();
      s.attendance.correct(
        classId: '8B',
        date: monday,
        marks: {
          ...s.attendance.register('8B', monday)!.marks,
          kofi: AttendanceMark.late,
        },
        by: Cast.okafor,
      );
      final saved = s.attendance.register('8B', monday)!;
      final late = [
        for (final e in saved.marks.entries)
          if (e.value == AttendanceMark.late) e.key,
      ];
      expect(late, isNotEmpty);
      final here = saved.marks.entries
          .firstWhere((e) => e.value == AttendanceMark.present)
          .key;
      final counts = {for (final id in late) id: told(s, id).length};

      final marks = {...saved.marks, here: AttendanceMark.absent};
      expect(
        [for (final x in s.attendance.toTell('8B', monday, marks)) x.id],
        [here],
      );
      s.attendance.correct(
        classId: '8B',
        date: monday,
        marks: marks,
        by: Cast.okafor,
      );

      expect(s.attendance.markFor(here, monday), AttendanceMark.absent);
      expect(told(s, here).first, endsWith('was marked absent on Monday'));
      for (final id in late) {
        expect(told(s, id), hasLength(counts[id]!), reason: id);
      }
      final after = s.attendance.register('8B', monday)!;
      expect(after.takenAt, saved.takenAt);
      expect(after.takenBy, saved.takenBy);
    });

    test('a false alarm is taken back', () {
      final s = demoSchool();
      final marks = {
        ...s.attendance.suggested('8B', tuesday),
        nina: AttendanceMark.absent,
      };
      s.attendance.take(
        classId: '8B',
        date: tuesday,
        marks: marks,
        by: Cast.okafor,
      );
      expect(told(s, nina).first, 'Nina was marked absent today');
      s.attendance.correct(
        classId: '8B',
        date: tuesday,
        marks: {...marks, nina: AttendanceMark.present},
        by: Cast.okafor,
      );
      expect(told(s, nina).first, 'Nina was in school today');
      expect(s.attendance.markFor(nina, tuesday), AttendanceMark.present);
    });

    test('there is nothing to correct before a register is taken', () {
      final s = demoSchool();
      s.attendance.correct(
        classId: '8B',
        date: tuesday,
        marks: s.attendance.suggested('8B', tuesday),
        by: Cast.okafor,
      );
      expect(s.attendance.register('8B', tuesday), isNull);
    });
  });

  group('the register', () {
    testWidgets('one late, one absent: saved, stamped, families told', (
      tester,
    ) async {
      final s = await open(tester);
      await shot(tester, 'register-1-open');
      expect(count(tester, AttendanceMark.present), 20);
      await tester.tap(find.text('Kofi'));
      await tester.tap(find.text('Nina'));
      await tester.pump();
      await tester.tap(find.text('Nina'));
      await settle(tester, 600);
      await shot(tester, 'register-2-marked');
      expect(count(tester, AttendanceMark.present), 18);
      expect(count(tester, AttendanceMark.late), 1);
      expect(count(tester, AttendanceMark.absent), 1);
      expect(
        find.text('2 families will be told: Kofi and Nina'),
        findsOneWidget,
      );
      expect(s.attendance.register('8B', tuesday), isNull);
      final kofiHeard = told(s, kofi).length;

      await tester.tap(find.text('Save register'));
      await settle(tester);
      await shot(tester, 'register-3-saved');
      final saved = s.attendance.register('8B', tuesday)!;
      expect(saved.marks[kofi], AttendanceMark.late);
      expect(saved.marks[nina], AttendanceMark.absent);
      expect(saved.count(AttendanceMark.present), 18);
      expect(saved.takenBy, Cast.okafor);
      expect(told(s, kofi), hasLength(kofiHeard + 1));
      expect(told(s, nina).first, 'Nina was marked absent today');
      expect(find.text('TAKEN'), findsOneWidget);
      expect(find.text('Taken by you'), findsOneWidget);
      expect(
        find.text('Saved. 2 families were told: Kofi and Nina'),
        findsOneWidget,
      );
    });

    testWidgets('a third tap brings a student back', (tester) async {
      await open(tester);
      for (final (late, absent) in [(1, 0), (0, 1), (0, 0)]) {
        await tester.tap(find.text('Kofi'));
        await settle(tester, 400);
        expect(count(tester, AttendanceMark.late), late);
        expect(count(tester, AttendanceMark.absent), absent);
      }
    });

    testWidgets('everyone is here: a wave that leaves the excused alone', (
      tester,
    ) async {
      final s = demoSchool();
      // Ayaan Morales has asked to be away today.
      s.leave.decide('leave-2', approve: true);
      await open(tester, school: s);
      expect(count(tester, AttendanceMark.excused), 1);
      await tester.tap(find.text('Kofi'));
      await settle(tester, 500);
      await tester.tap(find.text('Everyone else is here'));
      for (var i = 0; i < 8; i++) {
        for (var k = 0; k < 9; k++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        await shot(tester, 'register-wave-$i');
      }
      await settle(tester);
      expect(find.text('Everyone is marked'), findsOneWidget);
      expect(count(tester, AttendanceMark.late), 1);
      expect(count(tester, AttendanceMark.excused), 1);

      await tester.tap(find.text('Save register'));
      await settle(tester);
      final saved = s.attendance.register('8B', tuesday)!;
      expect(saved.marks['stu-139'], AttendanceMark.excused);
      expect(saved.count(AttendanceMark.present), 18);
    });

    testWidgets('everyone is here, with motion turned off', (tester) async {
      final s = await open(tester, calm: true);
      await tester.tap(find.text('Everyone is here'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Everyone is marked'), findsOneWidget);
      await tester.tap(find.text('Save register'));
      await settle(tester, 300);
      expect(
        s.attendance.register('8B', tuesday)!.count(AttendanceMark.present),
        20,
      );
      expect(find.text('Saved. Nobody needed to be told.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('holding a seat picks a mark directly', (tester) async {
      await open(tester);
      await tester.longPress(find.text('Maya'));
      await settle(tester, 900);
      expect(find.text('Not here, with permission'), findsOneWidget);
      await tester.tap(find.text('Not here, with permission'));
      await settle(tester, 900);
      expect(count(tester, AttendanceMark.excused), 1);
    });

    testWidgets('a register already taken can be corrected', (tester) async {
      final s = demoSchool();
      final before = s.attendance.register('7B', tuesday)!;
      final late = before.marks.entries
          .firstWhere((e) => e.value == AttendanceMark.late)
          .key;
      await open(tester, classId: '7B', school: s);
      expect(find.text('TAKEN'), findsOneWidget);
      expect(find.text('Taken by Ms Solberg'), findsOneWidget);
      // Nothing to save until something changes.
      expect(find.text('Save correction').hitTestable(), findsNothing);

      final name = s.directory.student(late).firstName;
      await tester.tap(find.text(name));
      await settle(tester, 600);
      expect(find.text('1 family will be told: $name'), findsOneWidget);
      await tester.tap(find.text('Save correction'));
      await settle(tester);
      final after = s.attendance.register('7B', tuesday)!;
      expect(after.marks[late], AttendanceMark.absent);
      expect(after.takenAt, before.takenAt);
      expect(after.takenBy, before.takenBy);
      expect(find.text('Saved. 1 family was told: $name'), findsOneWidget);
    });

    testWidgets('earlier days open as they were; days to come do not', (
      tester,
    ) async {
      final s = await open(tester);
      final strip = find.byType(DayStrip);
      Future<void> scrollToDays() async {
        await tester.scrollUntilVisible(
          strip,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await settle(tester, 300);
      }

      await scrollToDays();
      await tester.tap(find.descendant(of: strip, matching: find.text('16')));
      await settle(tester);
      expect(find.text('TAKEN'), findsOneWidget);
      expect(
        count(tester, AttendanceMark.late),
        s.attendance.register('8B', monday)!.count(AttendanceMark.late),
      );
      await scrollToDays();
      await tester.tap(find.descendant(of: strip, matching: find.text('20')));
      await settle(tester);
      expect(find.text('Friday 20 March is still to come'), findsOneWidget);
      expect(find.byType(RegisterRoom), findsNothing);
      expect(find.text('Save register'), findsNothing);
    });

    testWidgets('at a weekend it looks back at the week', (tester) async {
      await open(tester, school: demoSchool(DateTime(2026, 3, 14, 11)));
      expect(find.text('Last week'), findsOneWidget);
      expect(find.textContaining('Friday 13 March'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the list has the same actions', (tester) async {
      final s = await open(tester, size: const Size(390, 1900));
      await tester.tap(roundButton('Show as a list'));
      await settle(tester, 600);
      expect(find.byType(RegisterList), findsOneWidget);
      await tester.tap(button('Kofi Mbatha, late'));
      await tester.tap(button('Nina Usman, absent'));
      await settle(tester, 400);
      await shot(tester, 'register-list');
      await tester.tap(find.text('Save register'));
      await settle(tester);
      final saved = s.attendance.register('8B', tuesday)!;
      expect(saved.marks[kofi], AttendanceMark.late);
      expect(saved.marks[nina], AttendanceMark.absent);
      await tester.tap(roundButton('Show the seats'));
      await settle(tester, 600);
      expect(find.byType(RegisterRoom), findsOneWidget);
    });

    testWidgets('marks survive a look at another class', (tester) async {
      await open(tester);
      await tester.tap(find.text('Kofi'));
      await settle(tester, 300);
      await tester.tap(find.text('7B').first);
      await settle(tester, 900);
      expect(find.text('TAKEN'), findsOneWidget);
      await tester.tap(find.text('8B').first);
      await settle(tester, 900);
      expect(count(tester, AttendanceMark.late), 1);
    });

    testWidgets('leaving with unsaved marks asks first', (tester) async {
      final s = demoSchool();
      useScreen(tester, const Size(390, 1100));
      await pumpPage(
        tester,
        s,
        appPages.build(Feature.today),
        role: Role.teacher,
      );
      await settle(tester);
      await tester.tap(find.text('Take the register'));
      await settle(tester);
      await tester.tap(find.text('Kofi'));
      await settle(tester, 300);
      await tester.tap(roundButton('Back'));
      await settle(tester, 700);
      await tester.tap(find.text('Stay'));
      await settle(tester, 700);
      expect(find.byType(RegisterBoard), findsOneWidget);
      await tester.tap(roundButton('Back'));
      await settle(tester, 700);
      await tester.tap(find.text('Leave'));
      await settle(tester, 900);
      expect(find.byType(RegisterBoard), findsNothing);
      expect(s.attendance.register('8B', tuesday), isNull);
    });

    testWidgets('two students with one first name are told apart', (
      tester,
    ) async {
      await open(tester);
      await tester.tap(find.text('Ayaan M'));
      await settle(tester, 500);
      expect(find.text('1 family will be told: Ayaan M'), findsOneWidget);
    });

    testWidgets('seats where names fit, rows where they do not', (
      tester,
    ) async {
      for (final (size, scale, seats) in [
        (const Size(320, 900), 1.0, true),
        (const Size(320, 900), 1.3, false),
        (Screens.phone, 1.3, true),
        (Screens.tablet, 1.0, true),
        (Screens.tablet, 1.3, true),
      ]) {
        useScreen(tester, size);
        final s = demoSchool();
        s.leave.decide('leave-2', approve: true);
        await pumpPage(
          tester,
          s,
          KeyedSubtree(
            key: ValueKey((size, scale)),
            child: appPages.build(Feature.register, '8B'),
          ),
          role: Role.teacher,
          textScale: scale,
        );
        await settle(tester);
        expect(
          find.byType(RegisterRoom),
          seats ? findsOneWidget : findsNothing,
          reason: '$size at $scale',
        );
        if (seats) await tester.tap(find.text('Kofi'));
        await settle(tester, 500);
        await shot(tester, 'register-${size.width.round()}-$scale');
        expect(tester.takeException(), isNull);
      }
    });
  });
}
