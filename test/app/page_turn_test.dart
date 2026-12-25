import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/app.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/homework/student_list.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<School> open(WidgetTester tester, {bool calm = false}) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool();
    s.session
      ..signInAs(Cast.maya)
      ..learnSun()
      ..setReduceMotion(on: calm);
    await tester.pumpWidget(SundialApp(school: s));
    await settle(tester);
    return s;
  }

  int pagesOpen(WidgetTester tester) {
    var n = 0;
    tester.state<NavigatorState>(find.byType(Navigator).last).popUntil((r) {
      n++;
      return r.isFirst;
    });
    return n;
  }

  /// How far the whole page is from where it belongs.
  double shift(WidgetTester tester, Type page) =>
      tester.getTopLeft(find.byType(page)).dx;

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('a page is alive while it slides in on ${platform.name}', (
      tester,
    ) async {
      await open(tester);
      await tester.tap(find.text('All homework'));
      await tester.pump();
      for (var ms = 0; ms < 240; ms += 20) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(shift(tester, StudentList), greaterThan(0));
      // A frozen picture of the first frame would show no rows at all, since
      // they have only just begun to arrive.
      expect(
        tester
            .widgetList<SnapshotWidget>(find.byType(SnapshotWidget))
            .where((w) => w.controller.allowSnapshotting),
        isEmpty,
      );
      await settle(tester, 900);
      expect(shift(tester, StudentList), 0);
    }, variant: TargetPlatformVariant.only(platform));

    for (final gap in [100, 200, 300]) {
      testWidgets('two taps $gap ms apart open one page on ${platform.name}', (
        tester,
      ) async {
        await open(tester);
        final at = tester.getCenter(find.text('All homework'));
        await tester.tapAt(at);
        for (var ms = 0; ms < gap; ms += 20) {
          await tester.pump(const Duration(milliseconds: 20));
        }
        await tester.tapAt(at);
        await settle(tester);
        expect(pagesOpen(tester), 2);
      }, variant: TargetPlatformVariant.only(platform));
    }

    testWidgets('less motion keeps pages where they are on ${platform.name}', (
      tester,
    ) async {
      await open(tester, calm: true);
      await tester.tap(find.text('All homework'));
      await tester.pump();
      for (var ms = 0; ms < 500; ms += 20) {
        await tester.pump(const Duration(milliseconds: 20));
        expect(shift(tester, StudentList), 0);
      }
      await tester.tap(roundButton('Back'));
      await tester.pump();
      for (var ms = 0; ms < 200; ms += 20) {
        await tester.pump(const Duration(milliseconds: 20));
        expect(shift(tester, StudentList), 0);
      }
      await settle(tester, 900);
      expect(find.byType(StudentList), findsNothing);
    }, variant: TargetPlatformVariant.only(platform));
  }

  testWidgets('the page underneath takes no tap while one closes over it', (
    tester,
  ) async {
    await open(tester);
    final link = tester.getCenter(find.text('All homework'));
    await tester.tapAt(link);
    await settle(tester, 900);
    Navigator.of(tester.element(find.byType(StudentList))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tapAt(link);
    await settle(tester);
    expect(find.byType(StudentList), findsNothing);
    await tester.tapAt(link);
    await settle(tester);
    expect(find.byType(StudentList), findsOneWidget);
  });

  testWidgets('with less motion a swipe back still follows the finger', (
    tester,
  ) async {
    await open(tester, calm: true);
    await tester.tap(find.text('All homework'));
    await settle(tester, 900);
    final finger = await tester.startGesture(const Offset(5, 400));
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(const Offset(20, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(shift(tester, StudentList), greaterThan(100));
    await finger.moveBy(const Offset(120, 0));
    await tester.pump(const Duration(milliseconds: 16));
    await finger.up();
    await settle(tester);
    expect(find.byType(StudentList), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('the keyboard stays away on the way back to a search', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('More'));
    await settle(tester);
    await tester.showKeyboard(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'okafor');
    await settle(tester);
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.tap(find.text('Mr Okafor'));
    await settle(tester);
    expect(find.text('Email'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);

    await tester.tap(roundButton('Back').hitTestable());
    await settle(tester);
    expect(find.text('Email'), findsNothing);
    expect(find.text('Mr Okafor'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);
  });
}
