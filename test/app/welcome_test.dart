import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/app.dart';
import 'package:school_app/app/shell.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/account/role_disc.dart';
import 'package:school_app/features/account/role_ring.dart';
import 'package:school_app/features/account/welcome.dart';

import '../support/harness.dart';

const _question = 'Who are\nyou?';
const _hint = 'Pick one. You can switch later.';

void main() {
  setUpAll(loadAppFonts);

  Future<School> open(
    WidgetTester tester, {
    Size size = Screens.phone,
    double top = 47,
    double bottom = 34,
    double text = 1,
    bool calm = false,
    void Function(School school)? before,
  }) async {
    useScreen(tester, size, top: top, bottom: bottom);
    tester.platformDispatcher
      ..textScaleFactorTestValue = text
      ..accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
        disableAnimations: calm,
      );
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final school = demoSchool();
    before?.call(school);
    await tester.pumpWidget(SundialApp(school: school));
    await settle(tester, calm ? 100 : 4000);
    expect(find.byType(WelcomePage), findsOneWidget);
    return school;
  }

  Finder disc(Role role) =>
      find.byWidgetPredicate((w) => w is RoleDisc && w.role == role);

  /// The button of a role: its disc with its name.
  Rect button(WidgetTester tester, Role role) => tester.getRect(
    find.ancestor(of: disc(role), matching: find.byType(Pressable)),
  );

  bool picked(WidgetTester tester, Role role) =>
      tester.widget<RoleDisc>(disc(role)).picked;

  for (final (size, top, bottom, text) in [
    (const Size(360, 640), 24.0, 0.0, 1.0),
    (const Size(375, 667), 20.0, 0.0, 1.0),
    (const Size(360, 800), 32.0, 24.0, 1.0),
    (const Size(360, 800), 32.0, 24.0, 1.3),
    (const Size(412, 915), 32.0, 48.0, 1.15),
    (const Size(390, 844), 47.0, 34.0, 1.0),
    (const Size(393, 852), 59.0, 34.0, 1.2),
    (const Size(430, 932), 59.0, 34.0, 1.3),
    (const Size(673, 841), 32.0, 24.0, 1.0),
    (Screens.tablet, 24.0, 20.0, 1.0),
    (const Size(1280, 800), 24.0, 20.0, 1.0),
  ]) {
    testWidgets('asks who you are, with every role in sight, on '
        '${size.width.round()} by ${size.height.round()} at text size $text', (
      tester,
    ) async {
      await open(tester, size: size, top: top, bottom: bottom, text: text);
      final screen = Offset.zero & size;
      final roles = {for (final r in Role.values) r: button(tester, r)};
      for (final MapEntry(key: role, value: at) in roles.entries) {
        expect(find.text(role.label).hitTestable(), findsOneWidget);
        expect(at.shortestSide, greaterThanOrEqualTo(44), reason: role.label);
        expect(at.intersect(screen), at, reason: '${role.label} is cut off');
        for (final MapEntry(key: other, value: there) in roles.entries) {
          if (other == role) continue;
          expect(
            at.overlaps(there),
            isFalse,
            reason: '${role.label} is on top of ${other.label}',
          );
        }
      }

      void clear(Finder words) {
        final at = tester.getRect(words);
        for (final role in Role.values) {
          final circle = tester.getRect(disc(role));
          final name = tester.getRect(find.text(role.label).last);
          for (final there in [circle, name]) {
            expect(at.overlaps(there), isFalse, reason: '$words, $role');
          }
        }
      }

      clear(find.text(_question));
      clear(find.text(_hint));
      for (final role in Role.values) {
        await tester.tap(disc(role));
        await settle(tester, 900);
        expect(find.text(_question), findsNothing);
        expect(find.text(role.label), findsNWidgets(2));
        clear(find.text(role.label).first);
        clear(find.text(role.blurb));
        clear(find.text('Continue'));
        expect(tester.takeException(), isNull);
      }
    });
  }

  for (final (size, top, bottom, text) in [
    (const Size(320, 568), 20.0, 0.0, 1.0),
    (const Size(320, 568), 20.0, 0.0, 2.0),
    (const Size(390, 844), 47.0, 34.0, 2.0),
    (const Size(430, 932), 59.0, 34.0, 2.0),
    (const Size(412, 400), 32.0, 0.0, 1.0),
    (const Size(844, 390), 0.0, 21.0, 1.3),
  ]) {
    testWidgets('has the roles in a list on ${size.width.round()} by '
        '${size.height.round()} at text size $text', (tester) async {
      final school = await open(
        tester,
        size: size,
        top: top,
        bottom: bottom,
        text: text,
      );
      expect(find.text('Who are you?'), findsOneWidget);
      expect(find.text(_hint), findsOneWidget);
      for (final role in Role.values) {
        await Scrollable.ensureVisible(tester.element(disc(role)));
        await settle(tester, 100);
        await tester.tap(find.text(role.label));
        await settle(tester, 1200);
        expect(tester.takeException(), isNull);
        expect(picked(tester, role), isTrue);
        expect(find.text(role.blurb).hitTestable(), findsOneWidget);
        expect(disc(role).hitTestable(), findsOneWidget);
        expect(find.text('Continue').hitTestable(), findsOneWidget);
      }
      await tester.tap(find.text('Continue'));
      await settle(tester, 900);
      final signIn = find.widgetWithText(AppButton, 'Sign in');
      await tester.ensureVisible(signIn);
      await settle(tester, 300);
      await tester.tap(signIn);
      await settle(tester, 1500);
      expect(tester.takeException(), isNull);
      expect(school.session.role, Role.values.last);
    });
  }

  for (final role in Role.values) {
    testWidgets('leads to the app of ${role.name}', (tester) async {
      final school = await open(tester);
      await tester.tap(disc(role));
      await settle(tester, 900);
      await tester.tap(find.text('Continue'));
      await settle(tester, 900);
      final person = school.directory.person(Cast.demoFor[role]!);
      expect(find.text(person.name), findsOneWidget);
      await tester.tap(find.widgetWithText(AppButton, 'Sign in'));
      await settle(tester, 1500);
      expect(tester.takeException(), isNull);
      expect(find.byType(RoleShell), findsOneWidget);
      expect(school.session.me.id, person.id);
    });
  }

  testWidgets('follows the sun when it is dragged', (tester) async {
    await open(tester);
    // It is noon at first. In the morning it is on the right of the sundial and
    // the shadow falls to the left, where the first roles stand.
    final sun = await tester.startGesture(const Offset(195, 150));
    await sun.moveTo(const Offset(338, 200));
    await settle(tester, 300);
    expect(picked(tester, Role.student), isTrue);
    await sun.moveTo(const Offset(52, 200));
    await settle(tester, 300);
    expect(picked(tester, Role.student), isFalse);
    expect(picked(tester, Role.values.last), isTrue);
    await sun.up();
    await settle(tester, 900);
    expect(tester.takeException(), isNull);
    expect(find.text(Role.values.last.blurb), findsOneWidget);
  });

  testWidgets('keeps up with quick taps', (tester) async {
    await open(tester);
    for (final role in [...Role.values, ...Role.values.reversed]) {
      await tester.tap(disc(role));
      await tester.pump(const Duration(milliseconds: 90));
      expect(picked(tester, role), isTrue);
    }
    await settle(tester, 1500);
    expect(tester.takeException(), isNull);
    expect(find.text(Role.values.first.blurb), findsOneWidget);
    expect(find.text(Role.values.last.blurb), findsNothing);
  });

  testWidgets('can be answered before the sun is up', (tester) async {
    useScreen(tester, Screens.phone);
    await tester.pumpWidget(SundialApp(school: demoSchool()));
    await tester.pump(const Duration(milliseconds: 100));
    expect(disc(Role.parent).hitTestable(), findsNothing);
    // A tap anywhere brings the morning on.
    await tester.tapAt(const Offset(195, 600));
    await settle(tester, 500);
    await tester.tap(disc(Role.parent));
    await settle(tester, 900);
    expect(find.text('Continue').hitTestable(), findsOneWidget);
    expect(find.text(Role.parent.blurb), findsOneWidget);
  });

  testWidgets('does without motion', (tester) async {
    await open(tester, calm: true);
    expect(tester.hasRunningAnimations, isFalse);
    expect(find.text(_question), findsOneWidget);
    await tester.tap(disc(Role.librarian));
    await tester.pump();
    await tester.pump();
    expect(find.text(Role.librarian.blurb), findsOneWidget);
    expect(find.text('Continue').hitTestable(), findsOneWidget);
    expect(find.text(_question), findsNothing);
    await settle(tester, 300);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('is read out as a question with eight answers', (tester) async {
    final handle = tester.ensureSemantics();
    await open(tester);
    List<SemanticsNode> read() => [
      ...tester.semantics.simulatedAccessibilityTraversal(),
    ];
    var words = [for (final n in read()) n.label];
    expect(words, [
      'Sundial',
      'Who are you?',
      for (final role in Role.values) role.label,
      startsWith(_hint),
    ]);
    expect(
      tester.getSemantics(find.text(_question)),
      isSemantics(isHeader: true),
    );
    await tester.tap(disc(Role.driver));
    await settle(tester, 900);
    for (final role in Role.values) {
      expect(
        tester.getSemantics(disc(role)),
        isSemantics(
          isButton: true,
          hasSelectedState: true,
          isSelected: role == Role.driver,
          hasTapAction: true,
        ),
        reason: role.label,
      );
    }
    words = [for (final n in read()) n.label];
    expect(words[1], contains(Role.driver.blurb));
    expect(words, contains('Continue as ${Role.driver.label}'));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('leaves out a role that nobody has any more', (tester) async {
    final school = await open(
      tester,
      before: (s) => s.directory.setActive(Cast.mbeki, active: false),
    );
    expect(school.directory.person(Cast.mbeki).role, Role.frontDesk);
    expect(disc(Role.frontDesk), findsNothing);
    expect(find.byType(RoleDisc), findsNWidgets(Role.values.length - 1));
    await tester.tap(disc(Role.driver));
    await settle(tester, 900);
    expect(find.text(Role.driver.blurb), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('the ring has its places evenly along the curve', () {
    final ring = RoleRing(
      foot: const Offset(200, 300),
      across: 150,
      down: 320,
      start: 40,
      count: 8,
    );
    final gaps = [
      for (var i = 0; i < 7; i++)
        (ring.at(i + 1) - ring.at(i.toDouble())).distance,
    ];
    for (final gap in gaps) {
      // Straight across a bend is a little shorter than along it.
      expect(gap, inInclusiveRange(ring.step * .9, ring.step + .1));
    }
    for (var i = 0; i < 4; i++) {
      final left = ring.at(i.toDouble()), right = ring.at(7.0 - i);
      expect(left.dx + right.dx, closeTo(400, .5));
      expect(left.dy, closeTo(right.dy, .5));
    }
    expect(ring.at(0).dy, closeTo(340, 6));
    expect(ring.at(-9).dy, closeTo(300, .5));
  });
}
