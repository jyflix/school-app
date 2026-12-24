import '../models/models.dart';
import 'directory_store.dart';
import 'inbox_store.dart';
import 'store.dart';

/// Bus routes, live trips and vehicle checks.
class TransportStore extends SchoolStore {
  TransportStore(
    super.clock, {
    required this.directory,
    required this.inbox,
    required this.routes,
    required List<Trip> trips,
    required List<VehicleCheck> checks,
  }) : _trips = {for (final t in trips) t.id: t},
       _checks = [...checks];

  final DirectoryStore directory;
  final InboxStore inbox;
  final List<BusRoute> routes;

  /// The demo has no GPS, so a bus drives itself to the next stop in this many
  /// seconds. With a real tracker, replace [legProgress] with its position.
  static const legSeconds = 40;

  static const checklist = [
    'Tyres and wheels',
    'Lights and indicators',
    'Brakes',
    'Mirrors and windows',
    'Doors and emergency exit',
    'Seat belts',
    'First-aid kit',
    'Fire extinguisher',
  ];

  Map<String, Trip> _trips;
  List<VehicleCheck> _checks;

  /// When riders were ticked on and off. See [tickOn] and [tickOff].
  Map<String, DateTime> _ticks = {};

  BusRoute route(String id) => routes.firstWhere((r) => r.id == id);
  BusRoute? routeOfDriver(String driverId) =>
      routes.where((r) => r.driverId == driverId).firstOrNull;
  BusRoute? routeOfStudent(String studentId) {
    final id = directory.student(studentId).routeId;
    return id == null ? null : routes.where((r) => r.id == id).firstOrNull;
  }

  /// Morning until noon, afternoon after it.
  TripRun get currentRun =>
      clock.minuteOfDay < 12 * 60 ? TripRun.morning : TripRun.afternoon;

  /// Today's trip for a run. One that has not started yet is still returned.
  Trip trip(String routeId, TripRun run, {DateTime? date}) {
    final blank = Trip(routeId: routeId, date: dayOf(date ?? now), run: run);
    return _trips[blank.id] ?? blank;
  }

  /// The trip worth showing now: a running one, else the next one to run, else
  /// the last one that finished.
  Trip liveTrip(String routeId) {
    final am = trip(routeId, TripRun.morning);
    final pm = trip(routeId, TripRun.afternoon);
    if (am.state == TripState.running) return am;
    if (pm.state != TripState.waiting) return pm;
    return am.state == TripState.finished ? pm : trip(routeId, currentRun);
  }

  /// Stops in the order this run visits them. School is last in the morning and
  /// first in the afternoon.
  List<BusStop> stopsFor(Trip trip) {
    final stops = route(trip.routeId).stops;
    return trip.run == TripRun.morning ? stops : stops.reversed.toList();
  }

  BusStop currentStop(Trip trip) => stopsFor(trip)[trip.stopIndex];
  bool isLastStop(Trip trip) => trip.stopIndex >= stopsFor(trip).length - 1;

  List<Student> riders(String routeId, {String? stopId}) =>
      directory.students
          .where(
            (s) =>
                s.routeId == routeId && (stopId == null || s.stopId == stopId),
          )
          .toList()
        ..sort((a, b) => a.name.compareTo(b.name));

  /// How far the bus is between the previous stop and [Trip.stopIndex], 0 to 1.
  double legProgress(Trip trip) {
    if (!trip.moving || trip.departedAt == null) return 1;
    final ms = now.difference(trip.departedAt!).inMilliseconds;
    return (ms / (legSeconds * 1000)).clamp(0.0, 1.0);
  }

  /// Minutes until the bus is scheduled at a stop, including any delay. Null
  /// when it has been already.
  int? minutesTo(Trip trip, String stopId) {
    final stops = stopsFor(trip);
    final index = stops.indexWhere((s) => s.id == stopId);
    if (index < 0 || trip.state == TripState.finished) return null;
    if (trip.state == TripState.running && index < trip.stopIndex) return null;
    int planned(BusStop s) =>
        trip.run == TripRun.morning ? s.morning : s.afternoon;
    if (trip.state == TripState.waiting) {
      final wait =
          planned(stops[index]) + trip.delayMinutes - clock.minuteOfDay;
      return wait < 0 ? null : wait;
    }
    if (index == trip.stopIndex && !trip.moving) return 0;
    final fromHere = planned(stops[index]) - planned(stops[trip.stopIndex]);
    final leg = trip.stopIndex == 0
        ? 0
        : planned(stops[trip.stopIndex]) - planned(stops[trip.stopIndex - 1]);
    final left = trip.moving ? leg * (1 - legProgress(trip)) : 0;
    return (fromHere + left).ceil();
  }

  // Driving ------------------------------------------------------------------

  void start(String routeId, TripRun run) {
    final t = trip(routeId, run);
    if (t.state != TripState.waiting) return;
    _save(t.copyWith(state: TripState.running, stopIndex: 0, moving: false));
    _tellGuardians(
      riders(routeId).where((s) => !t.skipped.contains(s.id)),
      title: run == TripRun.morning
          ? 'The bus is on its way'
          : 'The bus home is boarding',
      body: '${route(routeId).name} has started. Follow it on the map.',
      routeId: routeId,
    );
  }

  /// Leaves the current stop for the next one.
  void depart(Trip t) {
    if (t.state != TripState.running || t.moving || isLastStop(t)) return;
    final next = t.copyWith(
      stopIndex: t.stopIndex + 1,
      moving: true,
      departedAt: now,
    );
    _save(next);
    final stop = currentStop(next);
    _tellGuardians(
      riders(
        t.routeId,
        stopId: stop.id,
      ).where((s) => !t.skipped.contains(s.id)),
      title: 'Bus is one stop away',
      body: 'Heading to ${stop.name} now.',
      routeId: t.routeId,
    );
  }

  void arrive(Trip t) {
    if (!t.moving) return;
    _save(t.copyWith(moving: false));
  }

  /// Ticks a rider on in the morning, or off in the afternoon at their stop.
  void toggleBoarded(Trip t, String studentId) {
    final next = {...t.boarded};
    final boarding = !next.remove(studentId);
    if (boarding) next.add(studentId);
    _save(
      t.copyWith(boarded: next, skipped: {...t.skipped}..remove(studentId)),
    );
    if (!boarding) return;
    final s = directory.student(studentId);
    _tellGuardians(
      [s],
      title: '${s.firstName} is on the bus',
      body: t.run == TripRun.morning
          ? 'Picked up at ${currentStop(t).name}.'
          : 'On the way home.',
      routeId: t.routeId,
    );
  }

  void toggleDropped(Trip t, String studentId) {
    final next = {...t.dropped};
    final dropping = !next.remove(studentId);
    if (dropping) next.add(studentId);
    _save(t.copyWith(dropped: next));
    if (!dropping) return;
    final s = directory.student(studentId);
    _tellGuardians(
      [s],
      title: '${s.firstName} got off the bus',
      body: 'Dropped at ${currentStop(t).name}.',
      routeId: t.routeId,
    );
  }

  /// [toggleBoarded], and remembers when.
  void tickOn(Trip t, String studentId) {
    _noteTime(_tickKey(t, studentId, 'on'));
    toggleBoarded(t, studentId);
  }

  /// [toggleDropped], and remembers when.
  void tickOff(Trip t, String studentId) {
    _noteTime(_tickKey(t, studentId, 'off'));
    toggleDropped(t, studentId);
  }

  /// When a rider got on. Null when they have not, or nobody noted the time.
  DateTime? gotOnAt(Trip t, String studentId) => t.boarded.contains(studentId)
      ? _ticks[_tickKey(t, studentId, 'on')]
      : null;

  /// When a rider got off. In the morning that is when the bus reached school.
  DateTime? gotOffAt(Trip t, String studentId) => !t.dropped.contains(studentId)
      ? null
      : t.run == TripRun.morning
      ? t.finishedAt
      : _ticks[_tickKey(t, studentId, 'off')];

  String _tickKey(Trip t, String studentId, String way) =>
      '${t.id}/$studentId/$way';

  /// Only today's times are worth keeping.
  void _noteTime(String key) => _ticks = {
    for (final e in _ticks.entries)
      if (sameDay(e.value, now)) e.key: e.value,
    key: now,
  };

  /// Marks a rider as not travelling on this trip.
  void toggleSkipped(Trip t, String studentId) {
    final next = {...t.skipped};
    if (!next.remove(studentId)) next.add(studentId);
    _save(
      t.copyWith(skipped: next, boarded: {...t.boarded}..remove(studentId)),
    );
  }

  /// Marks riders who were not at the stop, and tells their families.
  void leaveWithout(Trip t, Iterable<String> studentIds) {
    if (studentIds.isEmpty) return;
    _save(t.copyWith(skipped: {...t.skipped, ...studentIds}));
    for (final id in studentIds) {
      final s = directory.student(id);
      _tellGuardians(
        [s],
        title: 'The bus left without ${s.firstName}',
        body: '${s.firstName} was not at ${currentStop(t).name}.',
        routeId: t.routeId,
      );
    }
  }

  /// A family says whether their child is taking this bus. The driver is told.
  void setTravelling(
    Trip t,
    String studentId, {
    required bool travelling,
    required String by,
  }) {
    if (t.skipped.contains(studentId) != travelling) return;
    toggleSkipped(t, studentId);
    final name = directory.nameOf(studentId);
    final run = t.run == TripRun.morning ? 'this morning' : 'this afternoon';
    inbox.notify(
      [route(t.routeId).driverId],
      kind: AlertKind.bus,
      title: travelling
          ? '$name is taking the bus after all'
          : '$name is not taking the bus',
      body: 'For the run $run, from ${directory.nameOf(by)}.',
      link: 'riders',
    );
  }

  void finish(Trip t) {
    if (t.state != TripState.running) return;
    _save(
      t.copyWith(
        state: TripState.finished,
        moving: false,
        finishedAt: now,
        dropped: t.run == TripRun.morning ? t.boarded : t.dropped,
      ),
    );
    if (t.run == TripRun.morning) {
      _tellGuardians(
        [for (final id in t.boarded) directory.student(id)],
        title: 'The bus reached school',
        body: 'Everyone on board is through the gate.',
        routeId: t.routeId,
      );
    }
  }

  void reportDelay(Trip t, int minutes, String reason) {
    _save(t.copyWith(delayMinutes: minutes, delayReason: reason));
    if (minutes <= 0) return;
    _tellGuardians(
      riders(t.routeId),
      title: 'Bus running $minutes min late',
      body: reason,
      routeId: t.routeId,
    );
  }

  /// Raises an alarm with the school office straight away.
  void sos(String routeId, String driverId, String message) => inbox.notify(
    [
      directory.firstWithRole(Role.admin).id,
      directory.firstWithRole(Role.frontDesk).id,
    ],
    kind: AlertKind.urgent,
    title: 'Help needed on ${route(routeId).name}',
    body: '${directory.nameOf(driverId)}: $message',
    link: 'transport:$routeId',
  );

  void _save(Trip t) => commit(() => _trips = {..._trips, t.id: t});

  void _tellGuardians(
    Iterable<Student> students, {
    required String title,
    required String body,
    required String routeId,
  }) => inbox.notify(
    {for (final s in students) ...s.guardianIds},
    kind: AlertKind.bus,
    title: title,
    body: body,
    link: 'bus:$routeId',
  );

  // Vehicle checks -----------------------------------------------------------

  /// Newest first.
  List<VehicleCheck> checksFor(String routeId) =>
      _checks.where((c) => c.routeId == routeId).toList()
        ..sort((a, b) => b.date.compareTo(a.date));

  VehicleCheck? checkToday(String routeId) =>
      checksFor(routeId).where((c) => sameDay(c.date, now)).firstOrNull;

  void saveCheck(VehicleCheck check) {
    commit(
      () => _checks = [
        check,
        ..._checks.where(
          (c) => c.routeId != check.routeId || !sameDay(c.date, check.date),
        ),
      ],
    );
    if (check.allClear) return;
    final failed = [
      for (final e in check.passed.entries)
        if (!e.value) e.key.toLowerCase(),
    ];
    inbox.notify(
      [directory.firstWithRole(Role.admin).id],
      kind: AlertKind.bus,
      title: '${route(check.routeId).name} failed its check',
      body: 'Needs attention: ${failed.join(', ')}.',
      link: 'transport:${check.routeId}',
    );
  }

  @override
  String get key => 'transport';

  @override
  Json toJson() => {
    'trips': [for (final t in _trips.values) t.toJson()],
    'checks': [for (final c in _checks) c.toJson()],
    'ticks': {for (final e in _ticks.entries) e.key: e.value.toIso8601String()},
  };

  @override
  void restore(Json json) => commit(() {
    _trips = {for (final t in json.list('trips', Trip.fromJson)) t.id: t};
    _checks = json.list('checks', VehicleCheck.fromJson);
    final ticks = json.object('ticks');
    _ticks = {for (final id in ticks.keys) id: ticks.date(id)};
  });
}
