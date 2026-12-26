import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';

/// Draws every shared widget. Fails on layout errors; saves pictures when SHOTS
/// is set.
void main() {
  setUpAll(loadAppFonts);

  final dial = DayDial(
    start: TimetableStore.dayStart,
    end: TimetableStore.dayEnd,
    stops: [for (final b in TimetableStore.bells) (start: b.start, end: b.end)],
  );

  Widget heroPage(School s) => Scaffold(
    body: CustomScrollView(
      slivers: [
        SkyHero(
          greeting: 'Good morning, Maya',
          dial: dial,
          actions: [
            (c) => RoundButton(
              icon: Symbols.notifications_rounded,
              label: 'Notifications',
              color: c,
              badge: 3,
              onTap: () {},
            ),
            (c) => Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Avatar(s.session.me, size: 38),
            ),
          ],
          momentAt: (m) => DayMoment(
            eyebrow: 'Now',
            title: 'Science',
            detail: 'Lab 2 with Mr Okafor',
            badge: '${10 * 60 + 55 - m} min left',
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.all(20),
          sliver: SliverList.list(
            children: [
              for (var i = 0; i < 20; i++)
                RowTile(
                  leading: const SubjectMark('math'),
                  title: 'Ratio word problems $i',
                  subtitle: 'Due today, 5:00 pm',
                  onTap: () {},
                ),
            ],
          ),
        ),
      ],
    ),
  );

  testWidgets('sky hero through the day', (tester) async {
    useScreen(tester, Screens.phone);
    for (final (name, hour, minute, role, dark) in [
      ('0700', 7, 0, Role.driver, false),
      ('0805', 8, 5, Role.parent, false),
      ('1024', 10, 24, Role.student, false),
      ('1200', 12, 0, Role.teacher, false),
      ('1330', 13, 30, Role.admin, false),
      ('1430', 14, 30, Role.librarian, false),
      ('1700', 17, 0, Role.frontDesk, false),
      ('1024-dark', 10, 24, Role.student, true),
      ('1430-dark', 14, 30, Role.accountant, true),
    ]) {
      final s = demoSchool(DateTime(2026, 3, 17, hour, minute));
      await pumpPage(
        tester,
        s,
        KeyedSubtree(key: ValueKey(name), child: heroPage(s)),
        role: role,
        brightness: dark ? Brightness.dark : Brightness.light,
      );
      await settle(tester);
      await shot(tester, 'hero-$name');
    }
  });

  testWidgets('the sun can be dragged and springs back', (tester) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool();
    await pumpPage(tester, s, heroPage(s));
    await settle(tester);
    expect(find.text('31 min left'), findsOneWidget);
    final gesture = await tester.startGesture(const Offset(120, 200));
    await gesture.moveBy(const Offset(40, 0));
    await gesture.moveBy(const Offset(120, 0));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('31 min left'), findsNothing);
    await shot(tester, 'hero-drag');
    await gesture.up();
    await settle(tester);
    expect(find.text('31 min left'), findsOneWidget);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -140));
    await tester.pump();
    await shot(tester, 'hero-scroll-mid');
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
    await tester.pump();
    await shot(tester, 'hero-scroll-end');
  });

  testWidgets('a finger on the sun takes it up its steep path', (tester) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool(DateTime(2026, 3, 17, 8, 30));
    await pumpPage(tester, s, heroPage(s));
    await settle(tester);
    SkyPainter sky() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((c) => c.painter)
        .whereType<SkyPainter>()
        .first;
    final page = tester.state<ScrollableState>(find.byType(Scrollable).first);
    final morning = sky().t, arc = sky().arc;

    // Almost straight up, as the sun itself goes in the first lesson.
    final finger = await tester.startGesture(arc.at(morning));
    for (var t = morning; t < .6; t += .01) {
      await finger.moveTo(arc.at(t));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(sky().t, closeTo(.6, .02));
    expect(page.position.pixels, 0);
    await finger.up();
    await settle(tester);
    expect(sky().t, closeTo(morning, .001));

    // The same move beside the sun still scrolls the page.
    final beside = await tester.startGesture(
      arc.at(morning) + const Offset(120, 0),
    );
    for (var i = 0; i < 8; i++) {
      await beside.moveBy(const Offset(1, -12));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(sky().t, closeTo(morning, .001));
    expect(page.position.pixels, greaterThan(30));
    await beside.up();
    await settle(tester);
  });

  for (final brightness in Brightness.values) {
    testWidgets('widgets in ${brightness.name}', (tester) async {
      useScreen(tester, const Size(390, 2300));
      final s = demoSchool();
      final role = brightness == Brightness.light ? Role.student : Role.teacher;
      s.session.signInAs(Cast.demoFor[role]!);
      await pumpPage(
        tester,
        s,
        role: role,
        brightness: brightness,
        PageFrame(
          title: 'Homework',
          subtitle: 'Four things to hand in',
          actions: [
            RoundButton(
              icon: Symbols.search_rounded,
              label: 'Search',
              onTap: () {},
            ),
          ],
          bottom: AppButton(
            'Hand it in',
            wide: true,
            icon: Symbols.send_rounded,
            onPressed: () {},
          ),
          children: [
            Segments(
              options: const [(0, 'To do'), (1, 'Handed in'), (2, 'Marked')],
              value: 0,
              onChanged: (_) {},
            ),
            Section(
              title: 'Due soon',
              action: 'See all',
              onAction: () {},
              child: Rows(
                indent: 58,
                children: [
                  RowTile(
                    leading: const SubjectMark('math'),
                    title: 'Ratio word problems',
                    subtitle: 'Due today, 5:00 pm',
                    trailing: const Tag(
                      '25 min',
                      icon: Symbols.schedule_rounded,
                    ),
                    onTap: () {},
                  ),
                  RowTile(
                    leading: const SubjectMark('spanish'),
                    title: 'Mi fin de semana',
                    subtitle: 'Handed in yesterday',
                    trailing: const Tag('Waiting', tone: Tone.accent),
                    onTap: () {},
                  ),
                  RowTile(
                    leading: Avatar(s.session.me, live: true),
                    title: s.session.me.displayName,
                    subtitle: 'Class 8B',
                    onTap: () {},
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Tag('Plain'),
                Tag('Accent', tone: Tone.accent),
                Tag('Now', tone: Tone.live),
                Tag(
                  'Paid',
                  tone: Tone.good,
                  icon: Symbols.check_circle_rounded,
                ),
                Tag(
                  'Due soon',
                  tone: Tone.warn,
                  icon: Symbols.schedule_rounded,
                ),
                Tag('Late', tone: Tone.bad, icon: Symbols.error_rounded),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                for (final x in s.directory.students.take(6)) ...[
                  Avatar(x),
                  const SizedBox(width: 6),
                ],
              ],
            ),
            const SizedBox(height: 14),
            AvatarStack(s.directory.students.take(12).toList()),
            const SizedBox(height: 20),
            Panel(
              child: StatRow(
                children: [
                  const Stat(
                    label: 'Attendance',
                    value: '96%',
                    detail: 'Up 2% this month',
                    tone: Tone.good,
                  ),
                  Stat(
                    label: 'Collected',
                    value: s.finance.collectedOn(s.clock.today) > 0
                        ? r'$12.4k'
                        : '0',
                    detail: 'Today',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Note(
              'Registers close at 9:15. After that, ask the front desk.',
            ),
            const SizedBox(height: 16),
            const AppField(label: 'Title', hint: 'What is it about?'),
            const SizedBox(height: 14),
            const AppField(label: 'Email', error: 'No account uses that email'),
            const SizedBox(height: 14),
            Choices(
              options: const [
                (0, 'All'),
                (1, 'Maths'),
                (2, 'Science'),
                (3, 'History'),
                (4, 'Art'),
              ],
              value: 1,
              onChanged: (_) {},
            ),
            const SizedBox(height: 14),
            SwitchRow(
              title: 'Reduce motion',
              subtitle: 'Skip travel and loops',
              value: true,
              onChanged: (_) {},
            ),
            CountField(label: 'Points', value: 20, step: 5, onChanged: (_) {}),
            const SizedBox(height: 14),
            const ProgressLine(.64),
            const SizedBox(height: 14),
            Center(
              child: SunMeter(
                .96,
                child: Text(
                  '96%',
                  style: AppType.of(Palette.of(role, brightness)).figure,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                AppButton(
                  'Soft',
                  small: true,
                  kind: ButtonKind.soft,
                  onPressed: () {},
                ),
                const SizedBox(width: 8),
                AppButton(
                  'Delete',
                  small: true,
                  kind: ButtonKind.danger,
                  onPressed: () {},
                ),
                const SizedBox(width: 8),
                AppButton(
                  'Plain',
                  small: true,
                  kind: ButtonKind.plain,
                  onPressed: () {},
                ),
                const SizedBox(width: 8),
                const AppButton('Off', small: true, onPressed: null),
              ],
            ),
            const EmptyState(
              title: 'Nothing due',
              message: 'Enjoy the evening. New homework will show up here.',
              compact: true,
            ),
            const DateField(label: 'Due', value: null, onChanged: print),
          ],
        ),
      );
      await settle(tester);
      expect(tester.takeException(), isNull);
      await shot(tester, 'widgets-${brightness.name}');
    });

    testWidgets('charts in ${brightness.name}', (tester) async {
      useScreen(tester, const Size(390, 1500));
      final s = demoSchool();
      final p = Palette.of(Role.admin, brightness);
      const months = ['Oct', 'Nov', 'Dec', 'Jan', 'Feb', 'Mar'];
      const money = [
        ChartSeries('Collected', [
          128000,
          154000,
          98000,
          171000,
          143000,
          88000,
        ]),
        ChartSeries('Spent', [91000, 88000, 102000, 94000, 99000, 61000]),
      ];
      const marks = [
        ChartSeries('Maya', [76, 81, 86, 88]),
        ChartSeries('Class average', [70, 71, 73, 72]),
      ];
      String cash(double v) => '\$${(v / 1000).round()}k';
      String pct(double v) => '${v.round()}%';
      await pumpPage(
        tester,
        s,
        role: Role.admin,
        brightness: brightness,
        PageFrame(
          title: 'Insights',
          children: [
            ChartFrame(
              title: 'Money in and out',
              subtitle: 'Last six months',
              labels: months,
              series: money,
              format: cash,
              child: BarChart(labels: months, series: money, format: cash),
            ),
            const SizedBox(height: 30),
            ChartFrame(
              title: 'Maths',
              labels: const ['Baseline', 'Unit 1', 'Mid-term', 'Unit 2'],
              series: marks,
              format: pct,
              child: LineChart(
                labels: const ['Baseline', 'Unit 1', 'Mid-term', 'Unit 2'],
                series: marks,
                format: pct,
                low: 50,
                high: 100,
              ),
            ),
            const SizedBox(height: 30),
            RankedBars(
              items: const [
                ('Utilities', 2210),
                ('Canteen', 1980),
                ('Transport', 1500),
                ('Repairs', 140),
              ],
              format: (v) => '\$${v.round()}',
            ),
            const SizedBox(height: 30),
            ShareBar(
              format: (v) => '${v.round()}',
              parts: [
                (
                  name: 'Present',
                  value: 148,
                  color: p.good,
                  icon: Symbols.check_circle_rounded,
                ),
                (
                  name: 'Late',
                  value: 5,
                  color: p.warn,
                  icon: Symbols.schedule_rounded,
                ),
                (
                  name: 'Absent',
                  value: 3,
                  color: p.bad,
                  icon: Symbols.cancel_rounded,
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Sparkline([3, 5, 4, 7, 6, 9]),
          ],
        ),
      );
      await settle(tester);
      expect(tester.takeException(), isNull);
      await tester.tapAt(const Offset(200, 300));
      await settle(tester, 400);
      await shot(tester, 'charts-${brightness.name}');
    });
  }
}
