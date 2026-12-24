import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/transport/map/bus_map.dart';
import 'package:school_app/features/transport/map/bus_tracker.dart';

import '../support/harness.dart';

class _Show extends StatelessWidget {
  const _Show(
    this.route,
    this.stops, {
    this.run = TripRun.morning,
    this.follow = false,
    this.live = true,
    this.size = const Size(358, 300),
    this.homes = const {},
  });
  final BusRoute route;
  final double stops;
  final TripRun run;
  final bool follow;
  final bool live;
  final Size size;
  final Map<String, Person> homes;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size.width,
    height: size.height,
    child: BusMap(
      label: 'Map',
      follow: follow,
      homes: homes,
      buses: [
        MapBus(
          trip: Trip(
            routeId: route.id,
            date: DateTime(2026, 3, 17),
            run: run,
            state: live ? TripState.running : TripState.waiting,
            stopIndex: stops.ceil(),
            moving: stops != stops.roundToDouble(),
          ),
          motion: BusMotion(stops),
        ),
      ],
    ),
  );
}

void main() {
  setUpAll(loadAppFonts);

  for (final b in Brightness.values) {
    testWidgets('maps ${b.name}', (tester) async {
      final school = demoSchool();
      useScreen(tester, const Size(1160, 980));
      final t = school.transport;
      final maya = {'n4': school.directory.student(Cast.maya) as Person};
      await pumpPage(
        tester,
        school,
        Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                _Show(t.route('north'), 0, live: false, homes: maya),
                _Show(t.route('north'), 2.55, homes: maya),
                _Show(t.route('north'), 5),
                _Show(t.route('east'), 1.4),
                _Show(t.route('harbour'), 2),
                _Show(t.route('harbour'), 1.5, run: TripRun.afternoon),
                _Show(t.route('north'), 3.8, follow: true, homes: maya),
                _Show(t.route('east'), 2.5, follow: true),
                _Show(t.route('harbour'), 2.3, follow: true),
              ],
            ),
          ),
        ),
        role: Role.parent,
        brightness: b,
      );
      await settle(tester, 1500);
      expect(tester.takeException(), isNull);
      await shot(tester, 'maps-${b.name}');
    });
  }

  testWidgets('sizes', (tester) async {
    final school = demoSchool();
    useScreen(tester, const Size(1140, 1500));
    final t = school.transport;
    final maya = {'n4': school.directory.student(Cast.maya) as Person};
    await pumpPage(
      tester,
      school,
      Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              _Show(
                t.route('north'),
                2.55,
                homes: maya,
                size: const Size(786, 420),
              ),
              _Show(
                t.route('north'),
                2.55,
                homes: maya,
                size: const Size(288, 230),
              ),
              _Show(t.route('east'), 3, size: const Size(288, 230)),
              _Show(t.route('harbour'), 0.2, size: const Size(288, 230)),
              _Show(
                t.route('harbour'),
                3.3,
                homes: {'h3': maya['n4']!},
                size: const Size(288, 230),
              ),
              _Show(t.route('east'), 3.6, size: const Size(786, 420)),
              _Show(t.route('harbour'), 3.6, size: const Size(786, 420)),
            ],
          ),
        ),
      ),
      role: Role.driver,
    );
    await settle(tester, 1500);
    expect(tester.takeException(), isNull);
    await shot(tester, 'maps-sizes');
  });
}
