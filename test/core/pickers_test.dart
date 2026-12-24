import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<List<Object?>> open(
    WidgetTester tester,
    Future<Object?> Function(BuildContext context) ask, {
    Size size = Screens.phone,
    double textScale = 1,
    bool calm = false,
    Brightness brightness = Brightness.light,
    Role role = Role.student,
  }) async {
    final answers = <Object?>[];
    useScreen(tester, size);
    await pumpPage(
      tester,
      demoSchool(),
      Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: AppButton(
              'Ask',
              onPressed: () async => answers.add(await ask(context)),
            ),
          ),
        ),
      ),
      textScale: textScale,
      calm: calm,
      brightness: brightness,
      role: role,
    );
    await tester.tap(find.text('Ask'));
    return answers;
  }

  group('The day picker', () {
    Future<DateTime?> ask(BuildContext c) => pickDay(
      c,
      title: 'Due',
      value: DateTime(2026, 3, 18),
      first: DateTime(2026, 3, 17),
      last: DateTime(2026, 5, 20),
      schoolDaysOnly: true,
    );

    testWidgets('gives back the day that was tapped', (tester) async {
      final answers = await open(tester, ask);
      await settle(tester, 900);
      await shot(tester, 'day-picker');
      await chooseDay(tester, DateTime(2026, 4, 8));
      expect(answers, [DateTime(2026, 4, 8)]);
      expect(find.byType(MonthGrid), findsNothing);
    });

    testWidgets('offers no weekends and nothing out of range', (tester) async {
      final answers = await open(tester, ask);
      await settle(tester, 900);
      // Yesterday, then a Saturday.
      await tester.tap(find.text('16'));
      await tester.tap(find.text('21'));
      await settle(tester, 600);
      expect(answers, isEmpty);
      expect(find.byType(MonthGrid), findsOneWidget);
    });

    testWidgets('shows every number in full with large text', (tester) async {
      await open(
        tester,
        ask,
        size: Screens.small,
        textScale: 1.6,
        brightness: Brightness.dark,
        role: Role.parent,
      );
      await settle(tester, 900);
      expect(tester.takeException(), isNull);
      for (final n in ['20', '24', '25', '26', '28', '30']) {
        expect(find.text(n), findsOneWidget);
      }
      await shot(tester, 'day-picker-large');
    });
  });

  group('The time picker', () {
    Future<int?> ask(BuildContext c) =>
        pickTime(c, title: 'Starts', value: 11 * 60 + 30);

    testWidgets('lets the sun be dragged to a time', (tester) async {
      final answers = await open(tester, ask);
      for (final (i, ms) in [180, 160, 200, 260, 500].indexed) {
        await tester.pump(Duration(milliseconds: ms));
        await shot(tester, 'time-rise-$i');
      }
      final sky = tester.getRect(find.byType(TimeSky));
      Offset at(int minute) =>
          Offset(sky.left + TimeSky.xOf(minute, sky.width), sky.top + 70);
      final finger = await tester.startGesture(at(11 * 60 + 30));
      for (final hour in [12, 14, 16, 18, 19, 20]) {
        await finger.moveTo(at(hour * 60));
        await tester.pump(const Duration(milliseconds: 60));
        await shot(tester, 'time-drag-$hour');
      }
      await finger.moveTo(at(18 * 60 + 30));
      await finger.up();
      await settle(tester, 400);
      await tester.tap(roundButton('Five minutes later'));
      await settle(tester, 400);
      await tester.tap(find.text('Choose 6:35 pm'));
      await settle(tester, 700);
      expect(answers, [18 * 60 + 35]);
    });

    testWidgets('goes no further than the day it shows', (tester) async {
      final answers = await open(tester, ask);
      await settle(tester, 1200);
      final sky = tester.getRect(find.byType(TimeSky));
      await tester.tapAt(sky.centerRight - const Offset(2, 0));
      await settle(tester, 500);
      expect(find.text('9:00 pm'), findsOneWidget);
      expect(
        tester.widget<RoundButton>(roundButton('Five minutes later')).onTap,
        isNull,
      );
      await tester.tap(find.text('Choose 9:00 pm'));
      await settle(tester, 700);
      expect(answers, [21 * 60]);
    });

    for (final (name, size, scale, calm, brightness) in [
      ('small', Screens.small, 1.6, false, Brightness.dark),
      ('calm', Screens.phone, 1.0, true, Brightness.light),
      ('tablet', Screens.tablet, 1.0, false, Brightness.light),
    ]) {
      testWidgets('fits: $name', (tester) async {
        final answers = await open(
          tester,
          ask,
          size: size,
          textScale: scale,
          calm: calm,
          brightness: brightness,
          role: Role.teacher,
        );
        await settle(tester, 1200);
        await shot(tester, 'time-$name');
        await chooseTime(tester, 15 * 60 + 5);
        expect(answers, [15 * 60 + 5]);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
