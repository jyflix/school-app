import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/teaching/gradebook_parts.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  /// Opens on 8B, which is half marked. The other classes have no marks yet.
  Future<void> open(WidgetTester tester) async {
    useScreen(tester, Screens.phone);
    await pumpPage(
      tester,
      demoSchool(),
      appPages.build(Feature.gradebook),
      role: Role.teacher,
    );
    await settle(tester);
  }

  double top(WidgetTester tester) =>
      tester.getTopLeft(find.byType(MarkRow).first).dy;

  /// How far the class moves in each frame after [act].
  Future<List<double>> steps(
    WidgetTester tester,
    Future<void> Function() act,
  ) async {
    final tops = [top(tester)];
    await act();
    for (var i = 0; i < 40; i++) {
      await tester.pump(i == 0 ? null : const Duration(milliseconds: 16));
      tops.add(top(tester));
    }
    return [for (var i = 1; i < tops.length; i++) tops[i] - tops[i - 1]];
  }

  testWidgets('the class glides up and down when the chart goes and comes', (
    tester,
  ) async {
    await open(tester);
    for (final (name, way) in [('7A', -1), ('8B', 1)]) {
      final moves = await steps(tester, () => tester.tap(find.text(name)));
      final all = moves.fold(0.0, (a, b) => a + b);
      expect(all * way, greaterThan(150));
      for (final m in moves) {
        expect(m * way, inInclusiveRange(0, all.abs() / 3));
      }
    }
  });

  testWidgets('the bars grow each time a class with marks is chosen', (
    tester,
  ) async {
    await open(tester);
    final chart = find.descendant(
      of: find.byType(BarChart),
      matching: find.byType(CustomPaint),
    );
    // One for each stretch of the scale that somebody is in.
    final bars = paints
      ..rrect()
      ..rrect()
      ..rrect()
      ..rrect();
    expect(chart, bars);

    await tester.tap(find.text('7A'));
    await tester.pump();
    // They stay as they are while the chart folds away.
    expect(chart, bars);
    await settle(tester, 700);

    await tester.tap(find.text('8B'));
    await tester.pump();
    expect(chart, isNot(paints..rrect()));
    await settle(tester, 1000);
    expect(chart, bars);
  });

  testWidgets('chart and table can change places back and forth quickly', (
    tester,
  ) async {
    await open(tester);
    final button = find.byWidgetPredicate(
      (w) => w is Pressable && (w.label?.startsWith('Show as a ') ?? false),
    );
    for (var i = 0; i < 3; i++) {
      await tester.tap(button);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(tester.takeException(), isNull);
    }
    await settle(tester, 600);
    expect(find.byType(Table), findsOne);
    expect(find.byType(BarChart), findsNothing);
  });

  testWidgets('the first mark leaves the class where it is', (tester) async {
    await open(tester);
    await tester.tap(find.text('7A'));
    await settle(tester, 700);
    await tester.tap(find.text('Enter marks for 7A'));
    await settle(tester, 700);

    await tester.tap(find.text('7').last);
    await tester.pump();
    final before = top(tester);
    await tester.tap(find.text('8').last);
    await tester.pump();
    expect(top(tester), before);
    expect(find.text('average of 1 mark'), findsNothing);

    // The average and the chart come out when the keypad has gone.
    await settle(tester, 800);
    await tester.tap(find.text('Done'));
    await settle(tester, 700);
    expect(find.text('average of 1 mark'), findsOne);
    expect(tester.getSize(find.byType(BarChart)).height, greaterThan(100));
  });
}
