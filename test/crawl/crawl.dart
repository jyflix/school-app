import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/app.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';

/// One way of holding and reading a phone.
class Reader {
  const Reader(
    this.name,
    this.size, {
    this.textScale = 1,
    this.bold = false,
    this.look = Appearance.light,
    this.calm = false,
    this.top = 47,
    this.bottom = 34,
  });

  final String name;
  final Size size;
  final double textScale;

  /// Whether the phone is set to bold text, which makes words wider.
  final bool bold;
  final Appearance look;
  final bool calm;
  final double top;
  final double bottom;
}

/// The whole app, already signed in as [role]'s demo account.
Future<School> openApp(WidgetTester tester, Role role, Reader reader) async {
  useScreen(tester, reader.size, top: reader.top, bottom: reader.bottom);
  tester.platformDispatcher.textScaleFactorTestValue = reader.textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(boldText: reader.bold);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  final school = demoSchool();
  school.session
    ..signInAs(Cast.demoFor[role]!)
    ..learnSun()
    ..setAppearance(reader.look)
    ..setReduceMotion(on: reader.calm);
  await tester.pumpWidget(SundialApp(school: school));
  await settle(tester, 1200);
  return school;
}

/// What this role can reach from its tabs and its More page.
List<Feature> featuresFor(Role role) => {
  ...Feature.tabsFor(role),
  for (final f in Feature.values)
    if (f.roles.contains(role)) f,
}.toList();

/// The page on top of everything else.
Finder get topPage => find.byType(Scaffold).last;

/// Goes to [feature] straight from the first page, whatever was open. Signs
/// [role] in again if the last thing pressed was to leave.
Future<void> openFresh(
  WidgetTester tester,
  School school,
  Role role,
  Feature feature,
) async {
  if (!school.session.isSignedIn) {
    school.session.signInAs(Cast.demoFor[role]!);
    await settle(tester, 1200);
  }
  NavigatorState navigator() => tester.state(find.byType(Navigator).last);
  navigator().popUntil((r) => r.isFirst);
  await settle(tester, 500);
  navigator().context.open(feature);
  await settle(tester, 1200);
}

/// What a button or a row says, if it does anything. Going back does not count.
String? pressLabel(Widget w) => switch (w) {
  AppButton(:final label, onPressed: != null) => label,
  RoundButton(:final label, onTap: != null) when label != 'Back' => label,
  FloatingAction(:final label) => label,
  RowTile(:final title, onTap: != null) => title,
  _ => null,
};

/// What there is to press on the top page, each once: so many [buttons], and so
/// many [rows].
List<String> thingsToPress({required int buttons, int rows = 0}) {
  Iterable<String> on(bool Function(Widget w) test) => {
    for (final e
        in find
            .descendant(of: topPage, matching: find.byWidgetPredicate(test))
            .evaluate())
      ?pressLabel(e.widget),
  };
  return [
    ...on((w) => w is! RowTile).take(buttons),
    ...on((w) => w is RowTile).take(rows),
  ];
}

/// The button or row on the top page that says [label].
Finder pressable(String label) => find.descendant(
  of: topPage,
  matching: find.byWidgetPredicate((w) => pressLabel(w) == label),
);

/// Words on the screen that run on in the middle on the next line.
Set<String> splitWords(WidgetTester tester) {
  final view = tester.view;
  final screen = Offset.zero & view.physicalSize / view.devicePixelRatio;
  final found = <String>{};
  final texts = find.descendant(of: topPage, matching: find.byType(RichText));
  for (final e in texts.evaluate()) {
    final text = e.renderObject! as RenderParagraph;
    if (!text.hasSize || text.size.isEmpty) continue;
    if (!(text.localToGlobal(Offset.zero) & text.size).overlaps(screen)) {
      continue;
    }
    final plain = text.text.toPlainText();
    for (final word in RegExp(r"[\w'’]+").allMatches(plain)) {
      final boxes = text.getBoxesForSelection(
        TextSelection(baseOffset: word.start, extentOffset: word.end),
      );
      if (boxes.isEmpty) continue;
      if ((boxes.first.top - boxes.last.top).abs() > 6) {
        found.add('"${word[0]}" is split in "$plain"');
      }
    }
  }
  return found;
}

/// Opens every feature of [role] in turn, scrolls it to its end and back, and
/// reports each problem with the page it came from.
Future<void> crawl(WidgetTester tester, Role role, Reader reader) async {
  await openApp(tester, role, reader);
  final problems = <String>[];

  void check(String where) {
    for (
      Object? e = tester.takeException();
      e != null;
      e = tester.takeException()
    ) {
      problems.add('$where: ${'$e'.split('\n').take(3).join(' ')}');
    }
    for (final word in splitWords(tester)) {
      problems.add('$where: $word');
    }
  }

  check('opening the app');
  if (!reader.calm) {
    // Left alone, the app stops drawing so it does not drain the battery.
    await tester.pump(Awake.rest);
    await tester.pump();
    await tester.pump(const Duration(seconds: 10));
    if (tester.hasRunningAnimations) {
      problems.add('today: still moving when nobody touches the phone');
    }
    await tester.tapAt(const Offset(4, 4));
    await settle(tester, 300);
  }
  for (final feature in featuresFor(role)) {
    final navigator = tester.state<NavigatorState>(find.byType(Navigator).last);
    final tab = Feature.tabsFor(role).contains(feature);
    navigator.context.open(feature);
    await settle(tester, 1000);
    check('${feature.name}, first view');
    if (reader.calm && tester.hasRunningAnimations) {
      problems.add('${feature.name}: still moving with motion turned off');
    }

    final lists = find.descendant(
      of: topPage,
      matching: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    );
    if (lists.evaluate().isNotEmpty) {
      final position = tester.state<ScrollableState>(lists.first).position;
      for (var i = 0; i < 12 && position.extentAfter > 0; i++) {
        position.jumpTo(
          (position.pixels + position.viewportDimension * .8).clamp(
            0,
            position.maxScrollExtent,
          ),
        );
        await settle(tester, 300);
        check('${feature.name}, scrolled');
      }
    }
    if (!tab) {
      navigator.popUntil((r) => r.isFirst);
      await settle(tester, 600);
      check('${feature.name}, going back');
    }
  }
  expect(problems, isEmpty, reason: problems.join('\n'));
}
