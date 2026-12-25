import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';
import 'crawl.dart';

/// Presses the buttons on every page and looks at each frame that follows. What
/// changes may glide, fold or fade, but it starts from where it was: nothing
/// jumps to another place, and no list is gone from one frame to the next.
void main() {
  setUpAll(loadAppFonts);

  for (final role in Role.values) {
    testWidgets('no page jumps for the ${role.name}', (tester) async {
      final school = await openApp(
        tester,
        role,
        const Reader('phone', Screens.phone),
      );
      final trouble = <String>[];
      for (final feature in featuresFor(role)) {
        Future<void> open() async {
          // The last thing to press may have been to leave.
          if (!school.session.isSignedIn) {
            school.session.signInAs(Cast.demoFor[role]!);
            await settle(tester, 1200);
          }
          NavigatorState navigator() =>
              tester.state(find.byType(Navigator).last);
          navigator().popUntil((r) => r.isFirst);
          await settle(tester, 500);
          navigator().context.open(feature);
          await settle(tester, 1200);
        }

        await open();
        for (final label in _labels()) {
          await open();
          final button = _named(label);
          if (button.evaluate().isEmpty) continue;
          await tester.ensureVisible(button.first);
          await settle(tester, 300);
          final found = await _watch(tester, button);
          if (found != null && !_onPurpose.contains(label)) {
            trouble.add('${feature.name}, "$label": $found');
          }
        }
      }
      expect(trouble, isEmpty, reason: trouble.join('\n'));
    }, timeout: const Timeout(Duration(minutes: 10)));
  }
}

/// The keypad comes at once, because the row being marked scrolls above it.
const _onPurpose = {'Enter the last 10'};

/// The first few things to press on this page. For more of them:
///
/// ```bash
/// EACH=40 flutter test test/crawl/steady_test.dart
/// ```
List<String> _labels() {
  final on = find.descendant(
    of: topPage,
    matching: find.byWidgetPredicate(
      (w) =>
          w is AppButton && w.onPressed != null ||
          w is RoundButton && w.onTap != null && w.label != 'Back',
    ),
  );
  return {
    for (final e in on.evaluate())
      switch (e.widget) {
        AppButton(:final label) => label,
        RoundButton(:final label) => label,
        _ => '',
      },
  }.take(int.parse(Platform.environment['EACH'] ?? '6')).toList();
}

Finder _named(String label) => find.descendant(
  of: topPage,
  matching: find.byWidgetPredicate(
    (w) =>
        w is AppButton && w.label == label ||
        w is RoundButton && w.label == label,
  ),
);

/// Presses [button] and says what is wrong with the frames that follow, if
/// anything. Another page or a sheet that opens is a different matter.
Future<String?> _watch(WidgetTester tester, Finder button) async {
  final route = ModalRoute.of(tester.element(topPage));
  var before = _words(tester);
  await tester.tap(button.first, warnIfMissed: false);
  await tester.pump();
  for (var ms = 0; ms < 700; ms += 16) {
    if (!(route?.isCurrent ?? true)) return null;
    final after = _words(tester);
    final first = ms == 0;
    final moved = [
      for (final MapEntry(key: words, value: was) in before.entries)
        if ((was, after[words]) case ([final a], [final b])
            when a.ink > .6 && b.ink > .6)
          if ((b.at.topLeft - a.at.topLeft).distance > (first ? 12 : 110))
            words,
    ];
    if (moved.length > 2) return 'at $ms ms these jump: ${moved.take(5)}';
    final there = [
      for (final places in after.values)
        for (final now in places)
          if (now.ink > .2) now.at,
    ];
    final gone = [
      for (final MapEntry(key: words, value: was) in before.entries)
        if (!(after[words]?.any((now) => now.ink > .2) ?? false))
          // Other words in the same place are a change of words, not a loss.
          if (was.any(
            (a) => a.ink > .6 && !there.any((r) => r.overlaps(a.at.inflate(2))),
          ))
            words,
    ];
    if (gone.length > (first ? 3 : 7)) {
      return 'at $ms ms these are gone at once: ${gone.take(5)}';
    }
    before = after;
    await tester.pump(const Duration(milliseconds: 16));
  }
  return null;
}

/// One place where words stand, and how well they show there.
typedef _Place = ({Rect at, double ink});

/// Each line of words on the screen, and where it stands.
Map<String, List<_Place>> _words(WidgetTester tester) {
  final screen = Offset.zero & tester.view.physicalSize;
  final found = <String, List<_Place>>{};
  for (final e in find.byType(RichText).evaluate()) {
    final text = e.renderObject! as RenderParagraph;
    if (!text.hasSize || text.size.isEmpty) continue;
    final words = text.text.toPlainText();
    // Icons are letters of their own kind.
    if (words.trim().isEmpty || words.codeUnitAt(0) > 0xE000) continue;
    var ink = 1.0;
    var at = MatrixUtils.transformRect(
      text.getTransformTo(null),
      Offset.zero & text.size,
    );
    for (RenderObject? o = text; o != null; o = o.parent) {
      ink *= switch (o) {
        RenderOpacity(:final opacity) => opacity,
        RenderAnimatedOpacity(:final opacity) => opacity.value,
        RenderSliverOpacity(:final opacity) => opacity,
        RenderSliverAnimatedOpacity(:final opacity) => opacity.value,
        RenderOffstage(offstage: true) => 0,
        _ => 1,
      };
      if (o is RenderClipRect || o is RenderAbstractViewport) {
        final box = o as RenderBox;
        at = at.intersect(
          MatrixUtils.transformRect(
            box.getTransformTo(null),
            Offset.zero & box.size,
          ),
        );
      }
    }
    if (at.width < 2 || at.height < 2 || !at.overlaps(screen)) continue;
    (found[words] ??= []).add((at: at, ink: ink));
  }
  return found;
}
