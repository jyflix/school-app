import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/app.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/account/account_sheet.dart';
import 'package:school_app/features/account/crowd.dart';
import 'package:school_app/features/account/welcome_fit.dart';
import 'package:school_app/features/account/welcome_ground.dart';

import '../support/harness.dart';

/// Other tests ask the motion where everybody is. These look at the screen, so
/// they notice when something is where it should be and nobody can see it.
void main() {
  setUpAll(loadAppFonts);

  final film = GlobalKey();

  Future<School> open(WidgetTester tester, {Role? as}) async {
    final school = demoSchool();
    if (as != null) {
      school.session
        ..signInAs(Cast.demoFor[as]!)
        ..learnSun();
    }
    await tester.pumpWidget(
      RepaintBoundary(
        key: film,
        child: SundialApp(school: school),
      ),
    );
    await settle(tester, 4000);
    return school;
  }

  /// The colours on the screen by now.
  Future<Color Function(Offset at)> look(WidgetTester tester) async {
    final scene =
        film.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final width = scene.size.width.round();
    final bytes = (await tester.runAsync(() async {
      final image = await scene.toImage();
      final data = await image.toByteData();
      image.dispose();
      return data!;
    }))!;
    return (at) {
      final i = (at.dy.round() * width + at.dx.round()) * 4;
      return Color.fromARGB(
        255,
        bytes.getUint8(i),
        bytes.getUint8(i + 1),
        bytes.getUint8(i + 2),
      );
    };
  }

  Matcher like(Color color) => isSameColorAs(color, threshold: .01);

  /// The sun looks out on both sides of whoever is picked. On one of them the
  /// screen may end.
  Iterable<Color> besideThem(WidgetTester tester, Color Function(Offset) now) {
    final Crowd(:plan, :motion) = tester.widget(find.byType(Crowd));
    final corner = tester.getTopLeft(find.byType(Crowd));
    return [
      for (final side in [-1, 1])
        corner + motion.sun + Offset(side * 46, -24) * plan.unit,
    ].where((at) => at.dx > 0 && at.dx < Screens.phone.width).map(now);
  }

  testWidgets('everybody is there, and whoever is picked has their sun and '
      'their land', (tester) async {
    useScreen(tester, Screens.phone);
    await open(tester);
    Crowd crowd() => tester.widget(find.byType(Crowd));
    final Crowd(:plan, :land) = crowd();
    final last = plan.hills.length - 1;
    final field = Offset(4, plan.hills[last].at(4) + 20);

    var now = await look(tester);
    expect(now(field), like(land.at(null, plan.tone(last))));
    for (final (i, spot) in plan.spots.indexed) {
      // A bare sky or hill has a colour or two there.
      final colors = {
        for (var x = -24.0; x <= 24; x += 4)
          for (var y = -72.0; y <= -12; y += 4)
            now(spot.feet + Offset(x, y) * plan.unit),
      };
      expect(colors.length, greaterThan(8), reason: Role.values[i].label);
    }

    for (final (i, role) in Role.values.indexed) {
      await tester.tap(find.text(role.label));
      await settle(tester, 1500);
      now = await look(tester);
      expect(now(field), like(land.at(i, plan.tone(last))), reason: role.label);
      expect(
        besideThem(tester, now),
        anyElement(like(crowd().sun())),
        reason: role.label,
      );
      final button = tester.getRect(
        find.descendant(
          of: find.byType(WelcomeGround),
          matching: find.byType(Pressable),
        ),
      );
      expect(now(button.centerLeft + const Offset(6, 0)), like(Colors.white));
    }
  });

  testWidgets('the sun is behind who you are in the switcher', (tester) async {
    useScreen(tester, Screens.phone);
    await open(tester, as: Role.teacher);
    await tester.tap(find.byType(Avatar).first);
    await settle(tester, 1500);
    expect(find.byType(SwitchPerson).hitTestable(), findsOneWidget);
    final now = await look(tester);
    final Crowd(:sun) = tester.widget(find.byType(Crowd));
    expect(besideThem(tester, now), anyElement(like(sun())));
  });

  testWidgets('the whole page goes up in one piece when a sheet comes', (
    tester,
  ) async {
    const size = Size(390, 664);
    useScreen(tester, size, top: 24, bottom: 0);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await open(tester);
    await tester.tap(find.text(Role.driver.label));
    await settle(tester, 300);
    final before = await look(tester);
    final fit = tester.widget<WelcomeGround>(find.byType(WelcomeGround)).fit;
    await tester.tap(find.text(WelcomeWords.goAs(Role.driver)));
    await settle(tester, 300);
    final after = await look(tester);

    final page = tester.state<ScrollableState>(find.byType(Scrollable).first);
    final up = page.position.pixels;
    expect(up, greaterThan(40));
    final shade = Theme.of(tester.element(find.byType(BottomSheet)))
        .bottomSheetTheme
        .modalBarrierColor!;
    // Between the question, which goes, and the ground, whose words stay.
    final sheet = tester.getRect(find.byType(BottomSheet)).top;
    final other = <Offset>[];
    var seen = 0;
    final end = min(sheet, size.height - fit.ground - up);
    for (var y = max(0.0, fit.headBottom - up) + 6; y < end; y += 5) {
      for (var x = 3.0; x < size.width; x += 6) {
        seen++;
        final was = Color.alphaBlend(shade, before(Offset(x, y + up)));
        final now = after(Offset(x, y));
        if ((was.r - now.r).abs() + (was.g - now.g).abs() > .06) {
          other.add(Offset(x, y));
        }
      }
    }
    expect(seen, greaterThan(1000));
    // Up to half a pixel at the edges of things.
    expect(other.length, lessThan(seen * .04), reason: '${other.take(9)}');
  });

  testWidgets('the wave of colour runs on over the ground, however far the '
      'people are scrolled', (tester) async {
    const size = Size(360, 640);
    useScreen(tester, size, top: 24, bottom: 0);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await open(tester);
    await tester.tap(find.text(Role.student.label));
    await settle(tester, 900);
    final page = tester.state<ScrollableState>(find.byType(Scrollable).first);
    page.position.jumpTo(page.position.maxScrollExtent);
    await settle(tester, 100);
    await tester.tap(find.text(Role.frontDesk.label));
    await settle(tester, 96);
    final now = await look(tester);

    final Crowd(:land, :plan, :motion) = tester.widget(find.byType(Crowd));
    final fit = tester.widget<WelcomeGround>(find.byType(WelcomeGround)).fit;
    final edge = size.height - fit.ground;
    final wave = motion.floods.single;
    final middle = tester.getTopLeft(find.byType(Crowd)) + wave.from;

    /// How large the wave is where it ends along a line.
    double reached(double y, double tone) {
      final color = like(land.at(wave.person, tone));
      final end = Iterable<double>.generate(
        size.width.round(),
        (x) => x + 0.0,
      ).lastWhere((x) => color.matches(now(Offset(x, y)), {}));
      expect(end, lessThan(size.width - 1));
      return (Offset(end, y) - middle).distance;
    }

    expect(
      reached(edge + 3, plan.tone(plan.hills.length)),
      closeTo(reached(edge - 3, plan.tone(plan.hills.length - 1)), 2),
    );
  });
}
