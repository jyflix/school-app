import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/transport/transport.dart';

import '../support/harness.dart';

Widget page(Feature f, [String? arg]) => transportPages[f]!(arg);

void main() {
  setUpAll(loadAppFonts);

  testWidgets('trip phases', (tester) async {
    final (school, advance) = tickingSchool(DateTime(2026, 3, 17, 6, 55));
    final t = school.transport;
    useScreen(tester, const Size(390, 760), bottom: 0);
    await pumpPage(tester, school, page(Feature.trip), role: Role.driver);
    await settle(tester);
    await shot(tester, 'trip-1-before');
    Trip now() => t.trip('north', TripRun.morning);
    t.start('north', TripRun.morning);
    await settle(tester);
    await shot(tester, 'trip-2-first');
    for (final s in t.riders('north', stopId: 'n1').take(2)) {
      t.tickOn(now(), s.id);
    }
    await settle(tester, 1000);
    await shot(tester, 'trip-3-ticked');
    t.depart(now());
    advance(const Duration(seconds: 18));
    await settle(tester);
    await shot(tester, 'trip-4-moving');
    advance(const Duration(seconds: 40));
    for (var i = 0; i < 2; i++) {
      t.arrive(now());
      t.depart(now());
    }
    advance(const Duration(seconds: 40));
    t.arrive(now());
    t.depart(now());
    t.arrive(now());
    t.reportDelay(now(), 10, 'Roadworks');
    await settle(tester, 3000);
    await shot(tester, 'trip-5-lakeside');
  });

  testWidgets('trip sheets', (tester) async {
    final (school, advance) = tickingSchool(DateTime(2026, 3, 17, 14, 50));
    final t = school.transport;
    useScreen(tester, const Size(390, 760), bottom: 0);
    await pumpPage(tester, school, page(Feature.trip), role: Role.driver);
    Trip now() => t.trip('north', TripRun.afternoon);
    t.start('north', TripRun.afternoon);
    await settle(tester);
    await shot(tester, 'trip-6-school');
    await tester.tap(find.text('Everyone is on'));
    await tester.pump(const Duration(milliseconds: 16));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 160));
      await shot(tester, 'hopall-$i');
    }
    await settle(tester);
    await shot(tester, 'trip-7-all');
    for (var i = 0; i < 2; i++) {
      t.depart(now());
      t.arrive(now());
    }
    await settle(tester);
    await shot(tester, 'trip-8-off');
    await tester.tap(find.textContaining('Leave '));
    await settle(tester);
    await shot(tester, 'trip-9-ask');
    await tester.tap(find.textContaining('Wait at'));
    await settle(tester);
    await tester.tap(find.text('Running late'));
    await settle(tester);
    await shot(tester, 'trip-10-late');
    await tester.tap(find.text('10'));
    await tester.tap(find.text('Traffic'));
    await settle(tester);
    await shot(tester, 'trip-11-late2');
    await tester.tap(find.textContaining('Tell '));
    await settle(tester);
    final g = await tester.startGesture(
      tester.getCenter(find.text('Emergency')),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 900));
    await shot(tester, 'trip-12-hold');
    await tester.pump(const Duration(milliseconds: 900));
    await g.up();
    await settle(tester);
    await shot(tester, 'trip-13-told');
    await tester.tap(find.text('Someone is hurt'));
    await settle(tester);
    await shot(tester, 'trip-14-told2');
    await tester.tapAt(const Offset(200, 20));
    await settle(tester);
    while (!t.isLastStop(now())) {
      for (final s in t.riders('north')) {
        if (s.stopId == t.currentStop(now()).id || s.stopId == 'n5') {
          if (!now().dropped.contains(s.id)) t.tickOff(now(), s.id);
        }
      }
      t.depart(now());
      t.arrive(now());
    }
    await settle(tester);
    await shot(tester, 'trip-15-last');
    for (final s in t.riders('north')) {
      if (s.stopId == t.currentStop(now()).id) t.tickOff(now(), s.id);
    }
    await settle(tester);
    await tester.dragUntilVisible(
      find.textContaining('walked to the back'),
      find.byType(CustomScrollView),
      const Offset(0, -100),
    );
    await settle(tester, 600);
    await shot(tester, 'trip-16-seats');
    await tester.tap(find.textContaining('walked to the back'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 600));
    await shot(tester, 'trip-17-walk');
    await settle(tester);
    await shot(tester, 'trip-18-checked');
    await tester.drag(find.byType(SlideAction), const Offset(330, 0));
    await settle(tester);
    await shot(tester, 'trip-19-done');
    advance(const Duration(seconds: 1));
  });
}
