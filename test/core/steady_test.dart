import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/app/today_frame.dart';
import 'package:school_app/core/core.dart';

import '../support/harness.dart';

/// A page with one button that shows [show]'s toast.
Widget _toaster(void Function(BuildContext context) show) => Scaffold(
  body: Builder(
    builder: (context) =>
        Center(child: AppButton('Show', onPressed: () => show(context))),
  ),
);

void main() {
  setUpAll(loadAppFonts);

  group('A toast', () {
    testWidgets('undoes once, however often it is tapped', (tester) async {
      useScreen(tester, Screens.phone);
      var undone = 0;
      await pumpPage(
        tester,
        demoSchool(),
        _toaster(
          (c) =>
              Toast.show(c, 'Gone', action: 'Undo', onAction: () => undone++),
        ),
      );
      await tester.tap(find.text('Show'));
      await settle(tester, 600);
      final at = tester.getCenter(find.text('Undo'));
      await tester.tapAt(at);
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tapAt(at);
      await settle(tester, 1200);
      expect(undone, 1);
      expect(find.text('Undo'), findsNothing);
    });

    testWidgets('stays long enough to read when animations are off', (
      tester,
    ) async {
      useScreen(tester, Screens.phone);
      await pumpPage(
        tester,
        demoSchool(),
        _toaster((c) => Toast.show(c, 'Saved')),
        calm: true,
      );
      await tester.tap(find.text('Show'));
      await settle(tester, 2600);
      expect(find.text('Saved'), findsOneWidget);
      await settle(tester, 1200);
      expect(find.text('Saved'), findsNothing);
    });
  });

  testWidgets('the sky drifts without building or laying out anything', (
    tester,
  ) async {
    useScreen(tester, Screens.phone);
    // Frozen time, so that nothing but the scenery moves.
    await pumpPage(tester, demoSchool(), appPages.build(Feature.today, null));
    await settle(tester, 4000);
    expect(tester.binding.hasScheduledFrame, isTrue);

    final built = <Object>[];
    debugOnRebuildDirtyWidget = (e, _) => built.add(e.widget);
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    final sky = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is SkyPainter,
    );
    final before = tester.widget(sky.first);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    debugOnRebuildDirtyWidget = null;
    expect(built, isEmpty);
    expect(tester.widget(sky.first), same(before));
  });

  testWidgets('moving the sun with a screen reader ends where it began', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    useScreen(tester, Screens.phone);
    await pumpPage(tester, demoSchool(), appPages.build(Feature.today, null));
    await settle(tester, 2500);
    final sun = find.semantics.byLabel(RegExp('^Sundial'));
    String value() => sun.evaluate().first.value;
    final now = value();
    tester.semantics.performAction(sun, SemanticsAction.increase);
    await settle(tester, 300);
    expect(value(), isNot(now));

    // Back to the lesson that is on.
    tester.semantics.performAction(sun, SemanticsAction.decrease);
    await settle(tester, 1500);
    expect(value(), now);

    // Or simply on to the next thing on the page.
    tester.semantics.performAction(sun, SemanticsAction.increase);
    await settle(tester, 300);
    tester.semantics.performAction(
      sun,
      SemanticsAction.didLoseAccessibilityFocus,
    );
    await settle(tester, 1500);
    expect(value(), now);
    handle.dispose();
  });

  testWidgets('long titles keep their last word with large text', (
    tester,
  ) async {
    useScreen(tester, Screens.small);
    for (final title in [
      'The Wonderful Wizard of Oz',
      'The Chemical History of a Candle',
      'Science fair sign-ups close this Friday at noon',
    ]) {
      await pumpPage(
        tester,
        demoSchool(),
        PageFrame(key: ValueKey(title), title: title),
        textScale: 1.6,
      );
      await settle(tester, 600);
      final text = tester.renderObject<RenderParagraph>(
        find
            .descendant(
              of: find.byWidgetPredicate((w) => w is Text && w.maxLines == 3),
              matching: find.byType(RichText),
            )
            .first,
      );
      expect(text.didExceedMaxLines, isFalse, reason: title);
      await shot(tester, 'title-${title.length}');
    }
  });

  testWidgets('on a day without school, Today says so', (tester) async {
    late DayMoment saturday;
    late DayMoment friday;
    for (final (day, keep) in [
      (DateTime(2026, 3, 21, 11), (DayMoment m) => saturday = m),
      (DateTime(2026, 3, 20, 16), (DayMoment m) => friday = m),
    ]) {
      await pumpPage(
        tester,
        demoSchool(day),
        Builder(
          key: ValueKey(day),
          builder: (context) {
            keep(bellMoment(context, day.hour * 60));
            return const SizedBox();
          },
        ),
      );
    }
    expect(saturday.title, 'No school today');
    expect(saturday.detail, 'Back on Monday');
    expect(saturday.live, isFalse);
    expect(friday.detail, 'See you on Monday');
  });
}
