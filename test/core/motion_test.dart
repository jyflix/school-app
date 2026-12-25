import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/features/account/inbox.dart';

import '../support/harness.dart';

void main() {
  /// Shows [build] with a value the test can change.
  Future<void Function(T)> pumpWith<T>(
    WidgetTester tester,
    T first,
    Widget Function(BuildContext context, T value) build, {
    bool calm = false,
  }) async {
    useScreen(tester, Screens.phone);
    final value = ValueNotifier(first);
    addTearDown(value.dispose);
    await pumpPage(
      tester,
      demoSchool(),
      Scaffold(
        body: ValueListenableBuilder(
          valueListenable: value,
          builder: (context, v, _) => build(context, v),
        ),
      ),
      calm: calm,
    );
    await settle(tester, 600);
    return (v) => value.value = v;
  }

  group('a folding column', () {
    Widget column(BuildContext context, List<int> rows) => ListView(
      padding: EdgeInsets.zero,
      children: [
        FoldingColumn(
          children: [
            for (final n in rows)
              SizedBox(key: ValueKey(n), height: 50, child: Text('row $n')),
          ],
        ),
        const Text('below'),
      ],
    );
    double below(WidgetTester tester) =>
        tester.getTopLeft(find.text('below')).dy;

    testWidgets('closes the gap a row leaves, instead of jumping', (
      tester,
    ) async {
      final show = await pumpWith(tester, [1, 2, 3], column);
      expect(below(tester), 150);
      show([1, 3]);
      await tester.pump();
      expect(below(tester), 150, reason: 'nothing moves in the first frame');
      var last = 150.0;
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 40));
        expect(below(tester), lessThanOrEqualTo(last));
        expect(last - below(tester), lessThan(25), reason: 'no jump');
        last = below(tester);
      }
      await settle(tester, 400);
      expect(below(tester), 100);
      expect(find.text('row 2'), findsNothing);
    });

    testWidgets('a row that comes back goes on from where it was', (
      tester,
    ) async {
      final show = await pumpWith(tester, [1, 2, 3], column);
      show([1, 3]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 140));
      final half = below(tester);
      expect(half, inExclusiveRange(100, 150));
      show([1, 2, 3]);
      await tester.pump();
      expect((below(tester) - half).abs(), lessThan(3));
      await settle(tester, 500);
      expect(below(tester), 150);
      expect(find.text('row 2'), findsOneWidget);
      // In its own place, not at the end.
      expect(
        tester.getTopLeft(find.text('row 2')).dy,
        lessThan(tester.getTopLeft(find.text('row 3')).dy),
      );
    });

    testWidgets('takes no taps on a row that is leaving', (tester) async {
      var taps = 0;
      final show = await pumpWith(
        tester,
        [1, 2],
        (context, rows) => FoldingColumn(
          children: [
            for (final n in rows)
              GestureDetector(
                key: ValueKey(n),
                behavior: HitTestBehavior.opaque,
                onTap: () => taps++,
                child: SizedBox(height: 60, child: Text('row $n')),
              ),
          ],
        ),
      );
      show([2]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(find.text('row 1'), warnIfMissed: false);
      expect(taps, 0);
      await settle(tester, 400);
    });

    testWidgets('changes at once without motion', (tester) async {
      final show = await pumpWith(tester, [1, 2, 3], column, calm: true);
      show([3]);
      await tester.pump();
      expect(below(tester), 50);
      show([3, 4]);
      await tester.pump();
      expect(below(tester), 100);
    });

    testWidgets('survives many quick changes', (tester) async {
      final show = await pumpWith(tester, [1, 2, 3], column);
      for (final rows in [
        [2, 3],
        <int>[],
        [1, 2, 3, 4],
        [4],
        [4, 1],
        [1, 4, 2],
      ]) {
        show(rows);
        await tester.pump(const Duration(milliseconds: 50));
      }
      await settle(tester, 600);
      expect(tester.takeException(), isNull);
      expect(below(tester), 150);
    });
  });

  testWidgets('digits roll the short way round', (tester) async {
    final show = await pumpWith(
      tester,
      '9',
      (context, v) => Center(child: Odometer(v, style: context.type.number)),
    );
    show('0');
    await tester.pump();
    final seen = <String>{};
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      for (final t in tester.widgetList<Text>(
        find.descendant(of: find.byType(Odometer), matching: find.byType(Text)),
      )) {
        seen.add(t.data!);
      }
    }
    // 9, 0, and the 1 that waits above the 0. Not 8, 7, 6 on the way back.
    expect(seen.difference({'9', '0', '1'}), isEmpty);
    expect(find.text('0'), findsOneWidget);
  });

  testWidgets('words that swap are never read over each other', (tester) async {
    final show = await pumpWith(
      tester,
      'Lunch',
      (context, v) => Center(
        child: Swap(
          value: v,
          child: Text(v, style: context.type.display),
        ),
      ),
    );
    show('English');
    await tester.pump();
    double inkOf(String word) => tester
        .widgetList<FadeTransition>(
          find.ancestor(
            of: find.text(word),
            matching: find.byType(FadeTransition),
          ),
        )
        .fold(1, (ink, f) => ink * f.opacity.value);
    for (var ms = 0; ms < 260; ms += 10) {
      await tester.pump(const Duration(milliseconds: 10));
      if (find.text('Lunch').evaluate().isEmpty) break;
      expect(
        inkOf('Lunch') < .35 || inkOf('English') < .35,
        isTrue,
        reason: 'at $ms ms: ${inkOf('Lunch')} and ${inkOf('English')}',
      );
    }
    await settle(tester, 400);
    expect(find.text('Lunch'), findsNothing);
    expect(inkOf('English'), 1);
  });

  testWidgets('notifications fold away, and back open with Undo', (
    tester,
  ) async {
    useScreen(tester, Screens.phone);
    final school = demoSchool();
    await pumpPage(tester, school, const InboxPage());
    await settle(tester);
    final me = school.session.me.id;
    final total = school.inbox.forPerson(me).length;
    school.inbox.markAllRead(me);
    await settle(tester, 600);
    final clear = find.text('Clear $total read');
    await tester.ensureVisible(clear);
    await settle(tester, 400);
    await tester.tap(clear);
    await tester.pump();
    final heights = <double>[];
    double extent() => tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .maxScrollExtent;
    for (var i = 0; i < 12; i++) {
      heights.add(extent());
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(
      heights.toSet().length,
      greaterThan(4),
      reason: 'it folds: $heights',
    );
    await settle(tester, 800);
    expect(find.text('Nothing new'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await settle(tester, 900);
    expect(school.inbox.forPerson(me).length, total);
    expect(find.text('Nothing new'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
