import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/transport/transport.dart';

import '../support/harness.dart';

/// Every page of this area, for everyone who can open it, in every state it can
/// be in.
void main() {
  setUpAll(loadAppFonts);

  final scenes =
      <({String name, Role role, Widget Function() page, Setup set})>[
        // The driver's own pages.
        for (final (name, set) in _moments) ...[
          (
            name: 'Today, $name',
            role: Role.driver,
            page: DriverToday.new,
            set: set,
          ),
          (
            name: 'trip, $name',
            role: Role.driver,
            page: _open(.trip),
            set: set,
          ),
          (
            name: 'riders, $name',
            role: Role.driver,
            page: _open(.riders),
            set: set,
          ),
          (
            name: 'bus for a parent, $name',
            role: Role.parent,
            page: _open(.bus),
            set: set,
          ),
          (
            name: 'bus for a student, $name',
            role: Role.student,
            page: _open(.bus),
            set: set,
          ),
          (
            name: 'routes, $name',
            role: Role.admin,
            page: _open(.transport),
            set: set,
          ),
          (
            name: 'one route, $name',
            role: Role.frontDesk,
            page: _open(.transport, 'north'),
            set: set,
          ),
        ],
        (
          name: 'bus check, not done',
          role: Role.driver,
          page: _open(.vehicleCheck),
          set: (_, _) {},
        ),
        (
          name: 'bus check, all fine',
          role: Role.driver,
          page: _open(.vehicleCheck),
          set: (school, _) => school.transport.saveCheck(_check(school)),
        ),
        (
          name: 'bus check, with a problem',
          role: Role.driver,
          page: _open(.vehicleCheck),
          set: (school, _) => school.transport.saveCheck(
            _check(
              school,
              failed: 'Seat belts',
              note: 'Seat 7 does not click.',
            ),
          ),
        ),
      ];

  const sizes = [
    (
      name: 'on a phone',
      size: Screens.phone,
      scale: 1.0,
      dark: false,
      calm: false,
    ),
    (
      name: 'small, large text, dark',
      size: Screens.small,
      scale: 1.6,
      dark: true,
      calm: false,
    ),
    // Tall enough to build everything further down the page as well.
    (
      name: 'narrow and tall',
      size: Size(320, 4200),
      scale: 1.6,
      dark: false,
      calm: true,
    ),
    (
      name: 'without motion',
      size: Screens.phone,
      scale: 1.0,
      dark: true,
      calm: true,
    ),
    (
      name: 'on a tablet',
      size: Screens.tablet,
      scale: 1.0,
      dark: false,
      calm: false,
    ),
  ];

  for (final scene in scenes) {
    testWidgets(scene.name, (tester) async {
      for (final s in sizes) {
        final (school, advance) = tickingSchool();
        scene.set(school, advance);
        useScreen(tester, s.size);
        final wrong = await _errorsDuring(() async {
          await pumpPage(
            tester,
            school,
            KeyedSubtree(key: ValueKey(s.name), child: scene.page()),
            role: scene.role,
            brightness: s.dark ? Brightness.dark : Brightness.light,
            textScale: s.scale,
            calm: s.calm,
          );
          await settle(tester, 1200);
        });
        expect(wrong, isEmpty, reason: s.name);
        expect(find.byType(Scaffold), findsWidgets, reason: s.name);
      }
    });
  }

  group('links', () {
    testWidgets('bus:<route> turns to the child who rides it', (tester) async {
      final school = _withTwoRoutes();
      useScreen(tester, Screens.phone);
      await pumpPage(
        tester,
        school,
        transportPages[Feature.bus]!('east'),
        role: Role.parent,
      );
      await settle(tester);
      expect(school.session.focusStudent.id, Cast.leo);
      expect(find.text('East line'), findsOneWidget);
      expect(find.textContaining('Market Cross'), findsWidgets);
    });

    testWidgets('bus:<route> for somebody else’s bus says so', (tester) async {
      final school = demoSchool();
      useScreen(tester, Screens.phone);
      await pumpPage(
        tester,
        school,
        transportPages[Feature.bus]!('harbour'),
        role: Role.parent,
      );
      await settle(tester);
      expect(find.text('Maya is not on the Harbour line'), findsOneWidget);
      await tester.tap(find.text('Show Maya’s bus'));
      await settle(tester);
      expect(find.text('Reaches Lakeside at'), findsOneWidget);
    });

    testWidgets('bus:<route> that is gone', (tester) async {
      final school = demoSchool();
      useScreen(tester, Screens.phone);
      await pumpPage(
        tester,
        school,
        transportPages[Feature.bus]!('moon'),
        role: Role.student,
      );
      await settle(tester);
      expect(find.text('This route no longer runs'), findsOneWidget);
      await tester.tap(find.text('Show my bus'));
      await settle(tester);
      expect(find.text('Reaches Lakeside at'), findsOneWidget);
    });

    testWidgets('transport:<route> opens that route', (tester) async {
      final school = demoSchool();
      useScreen(tester, Screens.phone);
      await pumpPage(
        tester,
        school,
        transportPages[Feature.transport]!('harbour'),
        role: Role.admin,
      );
      await settle(tester);
      expect(find.text('Harbour line'), findsWidgets);
      expect(find.text('North loop'), findsNothing);
      expect(find.textContaining('Leaves Larkfield School'), findsOneWidget);
    });

    testWidgets('transport:<route> that is gone', (tester) async {
      final school = demoSchool();
      useScreen(tester, Screens.phone);
      await pumpPage(
        tester,
        school,
        transportPages[Feature.transport]!('moon'),
        role: Role.frontDesk,
      );
      await settle(tester);
      expect(find.text('This route no longer runs'), findsOneWidget);
    });
  });
}

/// What goes wrong in this area's own widgets while [body] runs. The sky at the
/// top of every Today page is shared, and has tests of its own.
Future<List<String>> _errorsDuring(Future<void> Function() body) async {
  final errors = <String>[];
  final report = FlutterError.onError;
  FlutterError.onError = (details) => errors.add('$details');
  try {
    await body();
  } finally {
    FlutterError.onError = report;
  }
  return [
    for (final e in errors)
      if (!e.contains('sky_hero.dart')) e,
  ];
}

typedef Setup = void Function(School school, void Function(Duration) advance);

Widget Function() _open(Feature feature, [String? arg]) =>
    () => transportPages[feature]!(arg);

/// The day's runs at the moments that look different.
final _moments = <(String, Setup)>[
  ('between runs', (_, _) {}),
  (
    'before the first run',
    (school, advance) => _reach(school, advance, hours: 20, minutes: 28),
  ),
  (
    'boarding at school',
    (school, advance) {
      advance(const Duration(hours: 4, minutes: 28));
      school.transport.start('north', TripRun.afternoon);
    },
  ),
  (
    'on the way home, late',
    (school, advance) {
      advance(const Duration(hours: 4, minutes: 30));
      final t = school.transport..start('north', TripRun.afternoon);
      Trip now() => t.trip('north', TripRun.afternoon);
      for (final s in t.riders('north')) {
        t.tickOn(now(), s.id);
      }
      t
        ..depart(now())
        ..arrive(now())
        ..depart(now())
        ..reportDelay(now(), 15, 'Roadworks on the bridge')
        ..sos('north', Cast.nowak, 'On the way to Lakeside.');
      advance(const Duration(seconds: 21));
    },
  ),
  (
    'at the last stop',
    (school, advance) {
      advance(const Duration(hours: 4, minutes: 50));
      final t = school.transport..start('north', TripRun.afternoon);
      Trip now() => t.trip('north', TripRun.afternoon);
      t.tickOn(now(), Cast.maya);
      while (!t.isLastStop(now())) {
        t
          ..depart(now())
          ..arrive(now());
      }
    },
  ),
  (
    'when it is all over',
    (school, advance) {
      advance(const Duration(hours: 5, minutes: 30));
      final t = school.transport..start('north', TripRun.afternoon);
      t.finish(t.trip('north', TripRun.afternoon));
    },
  ),
  ('at the weekend', (school, advance) => _reach(school, advance, hours: 96)),
];

void _reach(
  School school,
  void Function(Duration) advance, {
  required int hours,
  int minutes = 0,
}) => advance(Duration(hours: hours, minutes: minutes));

VehicleCheck _check(School school, {String? failed, String note = ''}) =>
    VehicleCheck(
      routeId: 'north',
      date: school.clock.now,
      passed: {
        for (final item in TransportStore.checklist) item: item != failed,
      },
      fuelPercent: 60,
      odometer: 84260,
      note: note,
    );

/// A demo school in which Leo takes another bus than Maya.
School _withTwoRoutes() {
  final school = demoSchool();
  final leo = school.directory.student(Cast.leo);
  school.directory.updatePerson(
    Student.fromJson({...leo.toJson(), 'routeId': 'east', 'stopId': 'e2'}),
  );
  return school;
}
