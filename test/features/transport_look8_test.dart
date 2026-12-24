import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/transport/transport.dart';

import '../support/harness.dart';

Widget page(Feature f, [String? arg]) => transportPages[f]!(arg);

void main() {
  setUpAll(loadAppFonts);
  final scenes = <(String, Role, Widget Function(), void Function(School, void Function(Duration)))>[
    ('today', Role.driver, () => const DriverToday(), (s, a) {}),
    ('trip-before', Role.driver, () => page(Feature.trip), (s, a) {}),
    ('trip-school', Role.driver, () => page(Feature.trip), (s, a) { a(const Duration(hours: 4, minutes: 28)); s.transport.start('north', TripRun.afternoon); }),
    ('trip-moving', Role.driver, () => page(Feature.trip), (s, a) { a(const Duration(hours: 4, minutes: 28)); final t = s.transport..start('north', TripRun.afternoon); for (final r in t.riders('north')) { t.tickOn(t.trip('north', TripRun.afternoon), r.id); } t.depart(t.trip('north', TripRun.afternoon)); a(const Duration(seconds: 20)); t.reportDelay(t.trip('north', TripRun.afternoon), 10, 'Roadworks'); }),
    ('trip-stop', Role.driver, () => page(Feature.trip), (s, a) { a(const Duration(hours: 4, minutes: 28)); final t = s.transport..start('north', TripRun.afternoon); for (final r in t.riders('north')) { t.tickOn(t.trip('north', TripRun.afternoon), r.id); } t.depart(t.trip('north', TripRun.afternoon)); t.arrive(t.trip('north', TripRun.afternoon)); t.depart(t.trip('north', TripRun.afternoon)); t.arrive(t.trip('north', TripRun.afternoon)); }),
    ('trip-am', Role.driver, () => page(Feature.trip), (s, a) { a(const Duration(hours: 20, minutes: 40)); s.transport.start('north', TripRun.morning); s.transport.toggleSkipped(s.transport.trip('north', TripRun.morning), s.transport.riders('north', stopId: 'n1')[2].id); }),
    ('riders', Role.driver, () => page(Feature.riders), (s, a) { s.transport.toggleSkipped(s.transport.trip('north', TripRun.afternoon), Cast.leo); }),
    ('check', Role.driver, () => page(Feature.vehicleCheck), (s, a) {}),
    ('bus', Role.parent, () => page(Feature.bus), (s, a) { a(const Duration(hours: 4, minutes: 28)); final t = s.transport..start('north', TripRun.afternoon); t.tickOn(t.trip('north', TripRun.afternoon), Cast.maya); t.depart(t.trip('north', TripRun.afternoon)); a(const Duration(seconds: 20)); t.reportDelay(t.trip('north', TripRun.afternoon), 10, 'Roadworks'); }),
    ('routes', Role.admin, () => page(Feature.transport), (s, a) { a(const Duration(hours: 4, minutes: 28)); final t = s.transport..start('north', TripRun.afternoon); t.depart(t.trip('north', TripRun.afternoon)); a(const Duration(seconds: 20)); s.transport.sos('north', Cast.nowak, 'On the way to Cedar Park, with 12 children on board.'); }),
    ('route', Role.frontDesk, () => page(Feature.transport, 'north'), (s, a) { a(const Duration(hours: 4, minutes: 28)); final t = s.transport..start('north', TripRun.afternoon); t.depart(t.trip('north', TripRun.afternoon)); a(const Duration(seconds: 20)); }),
  ];
  for (final (name, role, page, set) in scenes) {
    testWidgets(name, (tester) async {
      final old = FlutterError.onError;
      FlutterError.onError = (d) => debugPrint('$name: ${d.exceptionAsString().split('\n').first}');
      for (final (tag, size, scale, b) in [('s', const Size(320, 568), 1.6, Brightness.dark), ('st', const Size(320, 1900), 1.6, Brightness.dark), ('t', Screens.tablet, 1.0, Brightness.light)]) {
        final (school, advance) = tickingSchool();
        set(school, advance);
        useScreen(tester, size, top: 20, bottom: 0);
        await pumpPage(tester, school, KeyedSubtree(key: UniqueKey(), child: page()), role: role, brightness: b, textScale: scale);
        await settle(tester, 2600);
        await shot(tester, 'z-$name-$tag');
      }
      FlutterError.onError = old;
    });
  }
}
