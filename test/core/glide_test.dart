import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';

import '../crawl/crawl.dart';
import '../support/harness.dart';
import '../support/page_steps.dart';

/// Whatever comes, goes or changes places on a page glides there.
void main() {
  setUpAll(loadAppFonts);

  /// Lets the page move on, and sees that [what] goes from one height to
  /// another without a jump.
  Future<void> expectGlide(
    WidgetTester tester,
    Finder what, {
    required double from,
    required double to,
  }) async {
    var last = from;
    var steps = 0;
    for (var ms = 0; ms < 700; ms += 16) {
      await tester.pump(const Duration(milliseconds: 16));
      final now = tester.getTopLeft(what).dy;
      expect(
        (now - last).abs(),
        lessThan((to - from).abs() * .35),
        reason: 'a jump from $last to $now, $ms ms on its way to $to',
      );
      if (now != last) steps++;
      last = now;
    }
    expect(last, to);
    expect(steps, greaterThan(6));
  }

  /// How much of something can be seen, or 0 when it is not there.
  double inkOf(WidgetTester tester, Finder what) {
    if (what.evaluate().isEmpty) return 0;
    var ink = 1.0;
    for (final e
        in find
            .ancestor(
              of: what,
              matching: find.byWidgetPredicate(
                (w) => w is FadeTransition || w is Opacity,
              ),
            )
            .evaluate()) {
      ink *= switch (e.widget) {
        FadeTransition(:final opacity) => opacity.value,
        Opacity(:final opacity) => opacity,
        _ => 1,
      };
    }
    return ink;
  }

  double topOf(WidgetTester tester, String words) =>
      tester.getTopLeft(find.text(words)).dy;

  testWidgets('rows that come and go take their line with them', (
    tester,
  ) async {
    final show = await pumpWith(
      tester,
      [1, 2, 3],
      (context, rows) => ListView(
        padding: EdgeInsets.zero,
        children: [
          Rows.folding(
            children: [
              for (final n in rows)
                SizedBox(key: ValueKey(n), height: 80, child: Text('row $n')),
            ],
          ),
          const Text('below'),
        ],
      ),
    );
    // Three rows, and a line of one pixel between each two.
    expect(topOf(tester, 'below'), 242);
    expect(find.byType(Divider), findsNWidgets(2));
    show([1, 3]);
    await expectGlide(tester, find.text('below'), from: 242, to: 161);
    expect(find.byType(Divider), findsOneWidget);
    show([0, 1, 3]);
    await expectGlide(tester, find.text('below'), from: 161, to: 242);
    expect(find.byType(Divider), findsNWidgets(2));
  });

  testWidgets('two blocks swap from the top, and the page follows', (
    tester,
  ) async {
    var taps = 0;
    final show = await pumpWith(
      tester,
      true,
      (context, chart) => ListView(
        padding: EdgeInsets.zero,
        children: [
          SwapBlock(
            value: chart,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: chart ? () => taps++ : null,
              child: SizedBox(
                height: chart ? 400 : 120,
                child: Text(chart ? 'chart' : 'table'),
              ),
            ),
          ),
          const Text('below'),
        ],
      ),
    );
    show(false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(topOf(tester, 'chart'), 0);
    expect(topOf(tester, 'table'), 0);
    await tester.tap(find.text('chart'), warnIfMissed: false);
    expect(taps, 0, reason: 'what is leaving takes no taps');
    for (var ms = 0; ms < 420; ms += 20) {
      expect(
        inkOf(tester, find.text('chart')) < .35 ||
            inkOf(tester, find.text('table')) < .35,
        isTrue,
        reason: 'words over each other at $ms ms',
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    await settle(tester, 500);
    expect(find.text('chart'), findsNothing);
    show(true);
    await expectGlide(tester, find.text('below'), from: 120, to: 400);
  });

  testWidgets('what folds away keeps its words until it is gone', (
    tester,
  ) async {
    final show = await pumpWith<String?>(
      tester,
      'Save the changes',
      (context, words) =>
          Unfold(open: words != null, child: Text(words ?? 'Nothing to save')),
    );
    show(null);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.text('Save the changes'), findsOneWidget);
    expect(find.text('Nothing to save'), findsNothing);
    await settle(tester, 600);
    expect(find.text('Save the changes'), findsNothing);
  });

  testWidgets('bars slide to their new places', (tester) async {
    final show = await pumpWith(
      tester,
      [('Books', 30.0), ('Repairs', 20.0), ('Trips', 10.0)],
      (context, items) => ListView(
        padding: EdgeInsets.zero,
        children: [
          RankedBars(items: items, format: (v) => '$v'),
          const Text('below'),
        ],
      ),
    );
    final first = topOf(tester, 'Books');
    final third = topOf(tester, 'Trips');
    final below = topOf(tester, 'below');
    show([('Trips', 40), ('Repairs', 20), ('Books', 5)]);
    await expectGlide(tester, find.text('Trips'), from: third, to: first);
    expect(topOf(tester, 'Books'), third);
    show([('Trips', 40)]);
    await expectGlide(
      tester,
      find.text('below'),
      from: below,
      to: below - (third - first),
    );
  });

  testWidgets('the chosen one in a long row is always in sight', (
    tester,
  ) async {
    final show = await pumpWith(
      tester,
      11,
      (context, chosen) => Choices(
        options: [for (var n = 0; n < 12; n++) (n, 'Class $n')],
        value: chosen,
        onChanged: (_) {},
      ),
    );
    void expectInSight(int n) {
      final pill = tester.getRect(find.text('Class $n'));
      expect(pill.left, greaterThan(0));
      expect(pill.right, lessThan(Screens.phone.width));
    }

    expectInSight(11);
    show(0);
    await settle(tester, 700);
    expectInSight(0);
    // One that is in sight already stays where it is.
    final at = tester.getRect(find.text('Class 1'));
    show(1);
    await settle(tester, 700);
    expect(tester.getRect(find.text('Class 1')).left, closeTo(at.left, 1));
    show(6);
    await settle(tester, 700);
    expectInSight(6);
  });

  testWidgets('what a page offers at the bottom slides up and away', (
    tester,
  ) async {
    Widget page(BuildContext context, bool open) => PageFrame(
      title: 'Pupils',
      bottom: open ? AppButton('Save', onPressed: () {}) : null,
      floating: open
          ? null
          : FloatingAction('Add', icon: Symbols.add_rounded, onTap: () {}),
    );
    final show = await pumpWith(tester, false, page);
    final add = tester.getTopLeft(find.text('Add')).dy;
    show(true);
    await tester.pump();
    final save = find.text('Save');
    expect(tester.getTopLeft(save).dy, greaterThan(800));
    await tester.pump(const Duration(milliseconds: 100));
    expect(inkOf(tester, find.text('Add')), lessThan(.8));
    await settle(tester, 500);
    expect(find.text('Add'), findsNothing);
    final there = tester.getTopLeft(save).dy;
    expect(there, lessThan(790));
    show(false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getTopLeft(save).dy, greaterThan(there));
    await settle(tester, 600);
    expect(save, findsNothing);
    expect(tester.getTopLeft(find.text('Add')).dy, closeTo(add, 1));
  });

  testWidgets('with less motion, a page starts to go as soon as you go back', (
    tester,
  ) async {
    await openApp(
      tester,
      Role.student,
      const Reader('less motion', Screens.phone, calm: true),
    );
    final navigator = tester.state<NavigatorState>(find.byType(Navigator).last);
    navigator.context.open(Feature.idCard);
    await settle(tester, 1000);
    final page = tester.element(topPage);
    final there = find.byElementPredicate((e) => e == page);
    expect(inkOf(tester, there), 1);
    final at = tester.getTopLeft(there);
    navigator.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(inkOf(tester, there), lessThan(.8));
    expect(tester.getTopLeft(there), at, reason: 'it fades where it stands');
    await settle(tester, 700);
    expect(there, findsNothing);
  });
}
