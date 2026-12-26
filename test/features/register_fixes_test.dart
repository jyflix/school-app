import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/teaching/register_bar.dart';
import 'package:school_app/features/teaching/register_room.dart';
import 'package:school_app/features/teaching/register_seat.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<void> open(
    WidgetTester tester, {
    String? classId = '8B',
    String teacher = Cast.okafor,
    Size size = Screens.phone,
  }) async {
    final s = demoSchool()..session.signInAs(teacher);
    useScreen(tester, size);
    await pumpPage(
      tester,
      s,
      appPages.build(Feature.register, classId),
      role: Role.teacher,
    );
    await settle(tester);
  }

  /// Where every seat is, front row first.
  List<Rect> seats(WidgetTester tester) => [
    for (final e in find.byType(RegisterSeat).evaluate())
      tester.getRect(find.byWidget(e.widget)),
  ];

  testWidgets('the register opens on the class, not on what is around it', (
    tester,
  ) async {
    await open(tester);
    final foot = tester.getTopLeft(find.byType(RegisterBar)).dy;
    final inView = seats(tester).where((r) => r.bottom < foot).length;
    expect(inView, greaterThanOrEqualTo(12));
    // One button stands out, and that is the one that finishes the job.
    expect(
      [
        for (final b in tester.widgetList<AppButton>(find.byType(AppButton)))
          if (b.kind == ButtonKind.primary) b.label,
      ],
      ['Save register'],
    );
  });

  testWidgets('what else there is to do stands behind the class', (
    tester,
  ) async {
    await open(tester, size: const Size(390, 1500));
    final last = seats(tester).last.bottom;
    for (final text in ['Everyone is here', 'Answer', 'This week']) {
      expect(tester.getTopLeft(find.text(text)).dy, greaterThan(last));
    }
    // The seat itself says that there is something to answer.
    expect(find.text('Asked off'), findsOne);
  });

  for (final size in const [
    Screens.phone,
    Size(1366, 1024),
    Size(1920, 1080),
  ]) {
    testWidgets('the wave rolls over the whole floor: ${size.width}', (
      tester,
    ) async {
      await open(tester, size: size);
      await tester.ensureVisible(find.text('Everyone is here'));
      await settle(tester, 300);
      await tester.tap(find.text('Everyone is here'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final floor = find
          .descendant(
            of: find.byType(RegisterRoom),
            matching: find.byType(CustomPaint),
          )
          .first;
      final room = tester.getRect(floor);
      final canvas = TestRecordingCanvas();
      tester.widget<CustomPaint>(floor).painter!.paint(canvas, room.size);
      final drawn = [
        for (final call in canvas.invocations)
          if (call.invocation.memberName == #drawPath)
            (call.invocation.positionalArguments.first as Path).getBounds()
          else if (call.invocation.memberName == #clipRect)
            call.invocation.positionalArguments.first as Rect,
      ];
      expect(drawn, hasLength(4));
      for (final r in drawn) {
        expect(room.left + r.left, lessThanOrEqualTo(.01));
        expect(room.left + r.right, greaterThanOrEqualTo(size.width - .01));
      }
      await settle(tester);
    });
  }

  testWidgets('seats and list can change places back and forth quickly', (
    tester,
  ) async {
    await open(tester);
    for (var i = 0; i < 4; i++) {
      await tester.tap(
        roundButton(i.isEven ? 'Show as a list' : 'Show the seats'),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(tester.takeException(), isNull);
    }
    await settle(tester, 600);
    expect(find.byType(RegisterSeat), findsNWidgets(20));
  });

  testWidgets('one seat can be tapped round quickly', (tester) async {
    await open(tester);
    for (var i = 0; i < 6; i++) {
      await tester.tap(find.byType(RegisterSeat).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('the class it opens on starts the line of classes', (
    tester,
  ) async {
    // Teaches all eight classes, and 8B is the last of them.
    final s = demoSchool();
    final teacher = s.directory.teachers.firstWhere(
      (t) =>
          s.directory.homeroomsOf(t.id).isEmpty &&
          {for (final l in s.timetable.teachingLoad(t.id)) l.classId}.length ==
              8,
    );
    await open(tester, teacher: teacher.id);
    final line = find.byType(ChoicePill);
    expect(tester.widget<ChoicePill>(line.first).label, '8B');
    expect(line, findsNWidgets(8));
    final tops = {
      for (final e in line.evaluate())
        tester.getTopLeft(find.byWidget(e.widget)).dy,
    };
    expect(tops, hasLength(1));

    // It stays there when another class is looked at.
    await tester.tap(find.widgetWithText(ChoicePill, '5A'));
    await settle(tester, 700);
    expect(tester.widget<ChoicePill>(line.first).label, '8B');
    expect(tester.widget<ChoicePill>(line.at(1)).selected, isTrue);
  });
}
