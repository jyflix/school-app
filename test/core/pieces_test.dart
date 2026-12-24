import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/child_switch.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';

/// The pieces that move: pen, stamp, ticket, slider, calendar and keypad.
void main() {
  setUpAll(loadAppFonts);

  testWidgets('pen draws, reports strokes and plays them back', (tester) async {
    useScreen(tester, Screens.phone);
    var strokes = const <PenStroke>[];
    await pumpPage(
      tester,
      demoSchool(),
      StatefulBuilder(
        builder: (context, set) => Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              SizedBox(
                height: 240,
                child: Panel(
                  padding: EdgeInsets.zero,
                  child: PenPad(
                    strokes: strokes,
                    onChanged: (s) => set(() => strokes = s),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              if (strokes.length == 2)
                SizedBox(
                  height: 240,
                  child: Panel(
                    padding: EdgeInsets.zero,
                    child: PenReplay(strokes),
                  ),
                ),
              const SizedBox(height: 900),
            ],
          ),
        ),
      ),
    );
    final pad = tester.getTopLeft(find.byType(PenPad));
    Future<void> draw(List<Offset> path) async {
      final g = await tester.startGesture(pad + path.first);
      for (final p in path.skip(1)) {
        await g.moveTo(pad + p);
      }
      await tester.pump();
      await g.up();
      await tester.pump();
    }

    // A tick, then a long downward line that must not scroll the page.
    await draw([
      const Offset(60, 120),
      const Offset(80, 150),
      const Offset(140, 60),
    ]);
    await draw([
      for (var i = 0; i < 20; i++) Offset(200 + i * 6, 40 + i * 8.0),
    ]);
    expect(strokes, hasLength(2));
    expect(strokes.first.points.first, closeTo(60 / 350, .01));
    expect(tester.getTopLeft(find.byType(PenPad)), pad);
    await tester.pump(const Duration(milliseconds: 700));
    await shot(tester, 'pen-mid');
    await settle(tester);
    await shot(tester, 'pen-done');
  });

  testWidgets('slide to confirm needs the whole way', (tester) async {
    useScreen(tester, Screens.phone);
    var paid = 0;
    await pumpPage(
      tester,
      demoSchool(),
      Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const SizedBox(height: 60),
              SlideAction('Slide to pay \$420', onDone: () => paid++),
              const SizedBox(height: 20),
              const SlideAction('Nothing to pay', onDone: null),
            ],
          ),
        ),
      ),
    );
    final start = tester.getTopLeft(find.byType(SlideAction).first);
    final thumb = start + const Offset(30, 30);
    await tester.dragFrom(thumb, const Offset(150, 0));
    await settle(tester);
    expect(paid, 0);
    final g = await tester.startGesture(thumb);
    await g.moveBy(const Offset(30, 0));
    await g.moveBy(const Offset(140, 0));
    await tester.pump();
    await shot(tester, 'slide-mid');
    await g.moveBy(const Offset(160, 0));
    await g.up();
    await settle(tester);
    await shot(tester, 'slide-done');
    expect(paid, 1);
    await tester.dragFrom(thumb, const Offset(400, 0));
    await settle(tester);
    expect(paid, 1, reason: 'it only fires once');
  });

  for (final brightness in Brightness.values) {
    testWidgets('paper, calendar and keypad, ${brightness.name}', (
      tester,
    ) async {
      useScreen(tester, const Size(390, 1500));
      final s = demoSchool()..session.signInAs(Cast.demoFor[Role.parent]!);
      final now = s.clock.today;
      var torn = false;
      var month = now;
      var day = now;
      late StateSetter refresh;
      await pumpPage(
        tester,
        s,
        StatefulBuilder(
          builder: (context, set) {
            refresh = set;
            final p = context.colors;
            return Scaffold(
              body: ListView(
                padding: const EdgeInsets.fromLTRB(20, 40, 20, 40),
                children: [
                  const ChildSwitch(),
                  PaperTicket(
                    torn: torn,
                    body: Row(
                      children: [
                        Expanded(
                          child: Text('Gate pass', style: context.type.title),
                        ),
                        const Stamp('PAID', detail: '17 MAR'),
                      ],
                    ),
                    stub: Text('4 8 2 1', style: context.type.figure),
                  ),
                  const SizedBox(height: 30),
                  MonthGrid(
                    month: month,
                    onMonth: (m) => set(() => month = m),
                    day: (context, d) => MonthDay(
                      d,
                      today: sameDay(d, now),
                      selected: d.day == 25,
                      quiet: d.weekday > 5,
                      fill: d.day == 4 ? p.tint(p.bad, .3) : null,
                      dots: d.day % 6 == 0 ? [p.series[0], p.series[1]] : [],
                      onTap: () {},
                    ),
                  ),
                  const SizedBox(height: 20),
                  DayStrip(
                    days: schoolWeek(now),
                    value: day,
                    marked: (d) => d.weekday == 3,
                    onChanged: (d) => set(() => day = d),
                  ),
                  const SizedBox(height: 20),
                  Keypad(
                    onKey: (_) {},
                    onBack: () {},
                    extra: 'Absent',
                    onExtra: () {},
                  ),
                ],
              ),
            );
          },
        ),
        role: Role.parent,
        brightness: brightness,
      );
      await settle(tester);
      await shot(tester, 'pieces-${brightness.name}');
      refresh(() => torn = true);
      await tester.tap(roundButton('Next month'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 160));
      await shot(tester, 'pieces-move-${brightness.name}');
      await settle(tester);
      expect(find.text('April'), findsOneWidget);
      expect(tester.takeException(), isNull);
      // Choosing the other child moves the whole app to them.
      await tester.tap(find.text('Leo'));
      await settle(tester);
      expect(s.session.focusStudent.firstName, 'Leo');
    });
  }

  testWidgets('things fly from one place to another and clean up', (
    tester,
  ) async {
    useScreen(tester, Screens.phone);
    final from = GlobalKey(), to = GlobalKey();
    var landed = false;
    late BuildContext page;
    await pumpPage(
      tester,
      demoSchool(),
      Builder(
        builder: (context) {
          page = context;
          return Scaffold(
            body: Stack(
              children: [
                Positioned(
                  left: 20,
                  top: 600,
                  child: SizedBox(key: from, width: 60, height: 60),
                ),
                Positioned(
                  right: 20,
                  top: 80,
                  child: SizedBox(key: to, width: 30, height: 30),
                ),
              ],
            ),
          );
        },
      ),
    );
    flyTo(
      page,
      from: rectOf(from)!,
      to: rectOf(to)!,
      child: const Icon(Symbols.star_rounded, key: ValueKey('flying')),
    ).then((_) => landed = true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('flying')), findsOneWidget);
    await settle(tester, 700);
    expect(find.byKey(const ValueKey('flying')), findsNothing);
    expect(landed, isTrue);
  });
}
