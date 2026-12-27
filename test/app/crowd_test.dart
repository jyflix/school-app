import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/app.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/account/account_sheet.dart';
import 'package:school_app/features/account/crowd.dart';
import 'package:school_app/features/account/crowd_motion.dart';
import 'package:school_app/features/account/crowd_plan.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<CrowdPlan> plan(WidgetTester tester, {bool beside = false}) async {
    late CrowdPlan plan;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Role.teacher, Brightness.light),
        home: Builder(
          builder: (context) {
            final names = [for (final role in Role.values) role.label];
            plan = CrowdPlan(
              beside
                  ? CrowdFit.stripes(
                      context,
                      names: names,
                      style: context.type.row,
                      width: 342,
                      room: 520,
                    )
                  : CrowdFit.options(
                      context,
                      names: names,
                      style: context.type.row,
                      width: 376,
                    ).first,
              width: 390,
              top: 160,
            );
            return const SizedBox();
          },
        ),
      ),
    );
    return plan;
  }

  CrowdMotion motionOf(WidgetTester tester) => CrowdMotion(
    vsync: tester,
    hours: [for (final role in Role.values) role.hour],
  );

  for (final beside in [false, true]) {
    testWidgets('nothing jumps, however fast you tap, with names '
        '${beside ? 'beside' : 'under'} people', (tester) async {
      final motion = motionOf(tester)
        ..arrange(await plan(tester, beside: beside))
        ..arrive();
      final random = Random(7);
      Future<void> frame() => tester.pump(const Duration(milliseconds: 16));
      for (var i = 0; i < 90; i++) {
        await frame();
      }
      for (var tap = 0; tap < 250; tap++) {
        final before = {
          for (var i = 0; i < motion.people.length; i++)
            i: motion.people[i].lift.value,
        };
        motion.pick(random.nextInt(8));
        // Until the next frame everything is still where it was.
        for (final MapEntry(key: i, value: lift) in before.entries) {
          expect(motion.people[i].lift.value, lift);
        }
        final wait = 1 + random.nextInt(random.nextBool() ? 6 : 50);
        for (var f = 0; f < wait; f++) {
          final lifts = [for (final p in motion.people) p.lift.value];
          final arms = [for (final p in motion.people) p.pose.raise];
          final light = motion.light;
          final hour = motion.hour;
          await frame();
          for (final (i, person) in motion.people.indexed) {
            expect((person.lift.value - lifts[i]).abs(), lessThan(9));
            expect((person.pose.raise - arms[i]).abs(), lessThan(.2));
          }
          expect((motion.light - light).distance, lessThan(40));
          expect((motion.hour - hour).abs(), lessThan(.06));
        }
      }
      motion.dispose();
    });
  }

  testWidgets('the sun keeps its speed, however fast you tap along a hill', (
    tester,
  ) async {
    final p = await plan(tester);
    expect(p.spots.take(4).map((spot) => spot.hill).toSet(), hasLength(1));
    final motion = motionOf(tester)
      ..arrange(p)
      ..arrive(picked: 0);
    await settle(tester, 1500);
    final random = Random(3);
    var step = Offset.zero;
    var worst = 0.0;
    Future<void> frames(int count) async {
      for (var f = 0; f < count; f++) {
        final before = motion.sun;
        await tester.pump(const Duration(milliseconds: 16));
        final now = motion.sun - before;
        worst = max(worst, (now - step).distance);
        step = now;
      }
    }

    // From one end to the other and at rest again.
    motion.pick(3);
    await frames(120);
    final ordinary = worst;
    for (var tap = 0; tap < 600; tap++) {
      motion.pick(random.nextInt(4));
      await frames(2 + random.nextInt(18));
    }
    expect(worst, lessThan(ordinary * 1.5));
    motion.dispose();
  });

  testWidgets('whoever you are is there from the start, and the rest hurry', (
    tester,
  ) async {
    final motion = motionOf(tester)
      ..arrange(await plan(tester))
      ..arrive(picked: 5);
    addTearDown(motion.dispose);
    final you = motion.people[5];
    final others = [...motion.people]..remove(you);
    final Mover(:lift, :pose, :shown) = you;
    expect(shown.value, 1);
    expect(pose.raise, 1);
    expect(others.map((person) => person.isHidden), everyElement(isTrue));
    final height = lift.value;
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(lift.value, height);
    }
    // As soon as a sheet has come up.
    expect(
      others.map((person) => person.shown.value),
      everyElement(greaterThan(.95)),
    );
    await settle(tester, 900);
  });

  testWidgets('nobody rests with their eyes shut', (tester) async {
    final motion = motionOf(tester)
      ..arrange(await plan(tester))
      ..arrive();
    await settle(tester, 1500);
    bool shut() => motion.people.any((person) => person.pose.blink > 0);
    var seconds = 0.0;
    while (!shut()) {
      motion.idle(seconds += .05);
    }
    final painted = motion.blinks.value;
    motion.rest();
    expect(shut(), isFalse);
    expect(motion.blinks.value, painted + 1);
    // There is nothing to paint when they are open already.
    motion.rest();
    expect(motion.blinks.value, painted + 1);
    motion.dispose();
  });

  testWidgets('whoever is tapped while they show off does not start in the '
      'middle', (tester) async {
    final motion = motionOf(tester)
      ..arrange(await plan(tester))
      ..arrive();
    await settle(tester, 1500);
    motion.idle(5.6);
    await settle(tester, 300);
    final eager = motion.people.indexWhere((p) => p.pose.act < 1);
    expect(motion.people[eager].pose.act, inExclusiveRange(.2, .6));
    motion.pick(eager);
    var starts = 0;
    for (var f = 0; f < 110; f++) {
      final before = motion.people[eager].pose.act;
      await tester.pump(const Duration(milliseconds: 16));
      final after = motion.people[eager].pose.act;
      if (after >= before) continue;
      starts++;
      expect(before, greaterThan(.9));
    }
    expect(starts, 1);
    expect(motion.people[eager].pose.act, 1);
    motion.dispose();
  });

  testWidgets('the sun is never behind two people for long', (tester) async {
    final p = await plan(tester);
    final motion = motionOf(tester)
      ..arrange(p)
      ..arrive(picked: 2);
    int suns() =>
        [for (var i = 0; i < p.hills.length; i++) ...motion.sunsBehind(i)]
            .length;
    await settle(tester, 1500);
    expect(suns(), 1);
    // Over the first hill it hops, and there is only one.
    motion.pick(0);
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(suns(), 1);
    }
    // It sets behind the first while it rises behind the second.
    motion.pick(6);
    await tester.pump(const Duration(milliseconds: 60));
    expect(motion.sunsBehind(1), hasLength(1));
    await settle(tester, 300);
    expect(motion.sunsBehind(0), isEmpty);
    expect(suns(), 1);
    await settle(tester, 1200);
    expect((motion.sun - p.sunBehind(6)).distance, lessThan(1));
    motion.dispose();
  });

  testWidgets('a sun that is still on its way up turns back at once', (
    tester,
  ) async {
    final p = await plan(tester);
    final motion = motionOf(tester)
      ..arrange(p)
      ..arrive(picked: 6);
    await settle(tester, 1500);
    motion.pick(0);
    await tester.pump(const Duration(milliseconds: 80));
    // Down is up in numbers.
    var last = motion.sun.dy;
    await tester.pump(const Duration(milliseconds: 16));
    expect(motion.sun.dy, lessThan(last));
    last = motion.sun.dy;
    motion.pick(6);
    for (var frame = 0; frame < 30; frame++) {
      final sun = motion.sunsBehind(0).firstOrNull;
      if (sun == null) break;
      expect(sun.dy, greaterThanOrEqualTo(last - .01));
      last = sun.dy;
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(motion.sunsBehind(0), isEmpty);
    motion.dispose();
  });

  testWidgets('people look at a mouse, and at whoever is picked', (
    tester,
  ) async {
    useScreen(tester, Screens.phone);
    await tester.pumpWidget(SundialApp(school: demoSchool()));
    await settle(tester, 3600);
    final Crowd(:motion, :plan) = tester.widget(find.byType(Crowd));
    double look(Role role) =>
        motion.people[Role.values.indexOf(role)].pose.look.dx;
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    final heads = plan.hills.first.crest - 50;
    await mouse.moveTo(Offset(20, heads));
    await settle(tester, 500);
    expect(look(Role.teacher), lessThan(-.5));
    expect(look(Role.admin), lessThan(-.5));
    await mouse.moveTo(Offset(370, heads));
    await settle(tester, 500);
    expect(look(Role.teacher), greaterThan(.5));
    await mouse.moveTo(const Offset(-10, -10));
    await tester.tap(find.text(Role.parent.label));
    await settle(tester, 900);
    expect(look(Role.student), greaterThan(.5));
    expect(look(Role.teacher), lessThan(-.5));
    expect(look(Role.parent), closeTo(0, .05));
  });

  group('switching inside the app', () {
    Future<School> openSheet(
      WidgetTester tester,
      Role role, {
      Size size = const Size(360, 800),
      double top = 32,
      double bottom = 24,
    }) async {
      useScreen(tester, size, top: top, bottom: bottom);
      final s = demoSchool();
      s.session
        ..signInAs(Cast.demoFor[role]!)
        ..learnSun();
      await tester.pumpWidget(SundialApp(school: s));
      await settle(tester, 1500);
      await tester.tap(find.byType(Avatar).first);
      await settle(tester, 1500);
      expect(find.byType(SwitchPerson), findsOneWidget);
      return s;
    }

    Finder name(Role role) => find.descendant(
      of: find.byType(SwitchPerson),
      matching: find.text(role.label),
    );

    testWidgets('has everybody and the way out in sight', (tester) async {
      await openSheet(tester, Role.teacher);
      for (final role in Role.values) {
        expect(name(role).hitTestable(), findsOneWidget, reason: role.label);
      }
      expect(find.text('Sign out').hitTestable(), findsOneWidget);
      final Crowd(:picked, :roles) = tester.widget(find.byType(Crowd));
      expect(roles[picked!], Role.teacher);
    });

    testWidgets('leaves room to tap beside it on a low screen', (tester) async {
      const size = Size(390, 640);
      await openSheet(tester, Role.driver, size: size, top: 0, bottom: 0);
      expect(find.text('Sign out').hitTestable(), findsOneWidget);
      expect(tester.getRect(find.byType(BottomSheet)).top, 24);
      await tester.tapAt(const Offset(195, 12));
      await settle(tester, 900);
      expect(find.byType(BottomSheet), findsNothing);
    });

    for (final role in Role.values) {
      testWidgets('goes from ${role.name} to the next and back', (
        tester,
      ) async {
        final s = await openSheet(tester, role);
        // You are this one already, down to the child you are looking at.
        if (role == Role.parent) s.session.pickChild(Cast.leo);
        await tester.tap(name(role), warnIfMissed: false);
        await settle(tester, 900);
        expect(s.session.role, role);
        if (role == Role.parent) expect(s.session.focusStudent.id, Cast.leo);
        expect(find.byType(SwitchPerson), findsOneWidget);
        final next = Role.values[(role.index + 3) % Role.values.length];
        await tester.tap(name(next));
        await settle(tester, 1800);
        expect(tester.takeException(), isNull);
        expect(s.session.me.id, Cast.demoFor[next]);
        expect(find.byType(SwitchPerson), findsNothing);
        await tester.tap(find.byType(Avatar).first);
        await settle(tester, 1500);
        await tester.tap(name(role));
        await settle(tester, 1800);
        expect(s.session.me.id, Cast.demoFor[role]);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('is without those who leave while it is open', (tester) async {
      final s = await openSheet(tester, Role.admin);
      expect(name(Role.frontDesk), findsOneWidget);
      for (final id in [Cast.mbeki, Cast.duarte]) {
        s.directory.setActive(id, active: false);
      }
      await settle(tester, 1500);
      expect(tester.takeException(), isNull);
      expect(name(Role.frontDesk), findsNothing);
      final Crowd(:picked, :roles) = tester.widget(find.byType(Crowd));
      expect(roles[picked!], Role.admin);
      await tester.tap(name(Role.driver));
      await settle(tester, 1500);
      expect(s.session.role, Role.driver);
      expect(tester.takeException(), isNull);
    });
  });
}
