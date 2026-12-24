import 'dart:math' as math;

import '../models/models.dart';
import 'attendance_store.dart';
import 'directory_store.dart';
import 'front_desk_store.dart';
import 'inbox_store.dart';
import 'store.dart';

/// Bus routes, live trips, calls for help and vehicle checks.
class TransportStore extends SchoolStore {
  TransportStore(
    super.clock, {
    required this.directory,
    required this.inbox,
    required this.attendance,
    required this.frontDesk,
    required this.routes,
    required List<Trip> trips,
    required List<VehicleCheck> checks,
  }) : _trips = {for (final t in trips) t.id: t},
       _checks = [...checks];

  final DirectoryStore directory;
  final InboxStore inbox;
  final AttendanceStore attendance;
  final FrontDeskStore frontDesk;
  final List<BusRoute> routes;

  /// The demo has no GPS, so a bus drives itself to the next stop in this many
  /// seconds. With a real tracker, replace [legProgress] with its position.
  static const legSeconds = 40;

  /// A bus started this many minutes early at most is boarding until it is time
  /// to leave. Any earlier, and the run goes when the driver says.
  static const boardingMinutes = 30;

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

  List<BusAlarm> _alarms = [];

  /// When riders were ticked on and off, and when the bus got to each stop. See
  /// [tickOn], [tickOff] and [timeAt].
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

  /// The run to plan for: the one on the road, else the next one, which may be
  /// another day's.
  Trip tripAhead(String routeId) {
    final live = liveTrip(routeId);
    if (live.state == TripState.running) return live;
    if (isSchoolDay(now) && live.state == TripState.waiting) {
      if (!neverRan(live)) return live;
      if (live.run == TripRun.morning) return trip(routeId, TripRun.afternoon);
    }
    return trip(routeId, TripRun.morning, date: nextSchoolDay(now));
  }

  /// Whether nobody started a run, and by now nobody will.
  bool neverRan(Trip trip) =>
      trip.state == TripState.waiting &&
      sameDay(trip.date, now) &&
      clock.minuteOfDay > _scheduled(trip, stopsFor(trip).last) + 60;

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

  static int _scheduled(Trip trip, BusStop stop) =>
      trip.run == TripRun.morning ? stop.morning : stop.afternoon;

  /// Minutes until the bus reaches a stop, with any delay in it. Null when it
  /// has been already, or should have been and has not even set off.
  ///
  /// This and [timeAt] are the only places that work out when a bus comes.
  int? minutesTo(Trip trip, String stopId) {
    final stops = stopsFor(trip);
    final index = stops.indexWhere((s) => s.id == stopId);
    if (index < 0 || trip.state == TripState.finished) return null;
    final minute = clock.minuteOfDay;
    // What the timetable says, as late as the driver has said.
    final timetable =
        _scheduled(trip, stops[index]) + trip.delayMinutes - minute;
    if (trip.state == TripState.waiting) {
      final wait = timetable + daysBetween(now, trip.date) * 24 * 60;
      return wait < 0 ? null : wait;
    }
    if (index < trip.stopIndex) return null;
    if (index == trip.stopIndex && !trip.moving) return 0;
    final here = _scheduled(trip, stops[trip.stopIndex]);
    final leg = trip.moving && trip.stopIndex > 0
        ? here - _scheduled(trip, stops[trip.stopIndex - 1])
        : 0;
    final left = leg * (1 - legProgress(trip));
    // How long it takes from where the bus is.
    final ahead = _scheduled(trip, stops[index]) - here + left;
    final early = here - left - minute;
    final boarding = trip.stopIndex == 0 && early <= boardingMinutes;
    // A bus that left ahead of its time gets there ahead of it as well, but for
    // the delay. One that is behind already has some of the delay behind it.
    final wait = early > 0 && !boarding
        ? ahead + trip.delayMinutes
        : math.max(ahead, timetable);
    return wait.ceil();
  }

  /// The minute of the day at which the bus got to a stop, or will.
  int timeAt(Trip trip, BusStop stop) {
    if (_ticks[_stopKey(trip, stop)] case final at?) {
      return at.hour * 60 + at.minute;
    }
    final wait = trip.state == TripState.running
        ? minutesTo(trip, stop.id)
        : null;
    return wait == null
        ? _scheduled(trip, stop) + trip.delayMinutes
        : clock.minuteOfDay + wait;
  }

  static String _stopKey(Trip t, BusStop stop) => '${t.id}/at/${stop.id}';

  // Who rides ----------------------------------------------------------------

  /// Why a rider is not expected on a trip, or null when they are. Everything
  /// that depends on who is on a bus asks this: the driver's list, the family's
  /// pages and every notification.
  ///
  /// It reads the attendance and front desk stores too, so watch those as well
  /// in a `build` that calls it.
  String? whyAway(Trip trip, Student rider) {
    if (trip.boarded.contains(rider.id)) return null;
    if (trip.skipped.contains(rider.id)) return 'Not travelling';
    final today = sameDay(trip.date, now);
    if (trip.run == TripRun.morning) {
      if (!attendance.isExcused(rider.id, trip.date)) return null;
      return today ? 'On leave today' : 'On leave that day';
    }
    final mark = attendance.markFor(rider.id, trip.date);
    if (mark == AttendanceMark.absent || mark == AttendanceMark.excused) {
      return 'Not at school today';
    }
    switch (collection(rider.id, trip.date)?.state) {
      case PassState.used:
        return 'Collected early';
      case PassState.active:
        return 'Being collected';
      case _:
    }
    final visit = frontDesk
        .healthVisits(studentId: rider.id)
        .where((v) => sameDay(v.at, trip.date))
        .firstOrNull;
    if (visit?.outcome == CareOutcome.sentHome) return 'Sent home';
    // Someone with leave who came in after all goes home on the bus.
    return attendance.standing(rider.id, trip.date) == AttendanceMark.excused
        ? 'On leave today'
        : null;
  }

  /// The gate pass that takes a child home on a day, used or not. One that
  /// nobody came with for an hour no longer keeps a child off the bus.
  GatePass? collection(String studentId, DateTime date) {
    final passes = [
      for (final p in frontDesk.passes(studentId: studentId))
        if (sameDay(p.pickupAt, date)) p,
    ];
    return passes.where((p) => p.state == PassState.used).firstOrNull ??
        passes
            .where(
              (p) =>
                  p.state == PassState.active &&
                  now.difference(p.pickupAt) < const Duration(hours: 1),
            )
            .firstOrNull;
  }

  /// Everyone on a trip's route, and anyone else who got on.
  List<Student> ridersOf(Trip trip) {
    final riders = this.riders(trip.routeId);
    final ids = {for (final s in riders) s.id};
    return [
      ...riders,
      for (final id in trip.boarded)
        if (!ids.contains(id)) directory.student(id),
    ];
  }

  /// The riders a trip still matters to: everyone expected on it who has not
  /// got off.
  List<Student> expected(Trip trip) => [
    for (final s in ridersOf(trip))
      if (!trip.dropped.contains(s.id) && whyAway(trip, s) == null) s,
  ];

  /// The children on the bus right now.
  List<Student> onBoard(Trip trip) => [
    for (final s in ridersOf(trip))
      if (trip.boarded.contains(s.id) && !trip.dropped.contains(s.id)) s,
  ];

  // Driving ------------------------------------------------------------------

  void start(String routeId, TripRun run) {
    final t = trip(routeId, run);
    if (t.state != TripState.waiting) return;
    _noteTime(_stopKey(t, stopsFor(t).first));
    _save(t.copyWith(state: TripState.running, stopIndex: 0, moving: false));
    _tellGuardians(
      expected(t),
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
      // On the way home only those on the bus are coming.
      (t.run == TripRun.morning ? expected(t) : onBoard(t)).where(
        (s) => s.stopId == stop.id,
      ),
      title: 'Bus is one stop away',
      body: 'Heading to ${stop.name} now.',
      routeId: t.routeId,
    );
  }

  void arrive(Trip t) {
    if (!t.moving) return;
    _noteTime(_stopKey(t, currentStop(t)));
    _save(t.copyWith(moving: false));
  }

  /// Ticks a rider on, or takes the tick back. What the family said about them
  /// stays, in case it was the wrong name.
  void toggleBoarded(Trip t, String studentId) {
    final next = {...t.boarded};
    final boarding = !next.remove(studentId);
    if (boarding) next.add(studentId);
    _save(t.copyWith(boarded: next));
    final s = directory.student(studentId);
    final about = _tickKey(t, studentId, 'on');
    if (!boarding) {
      return _correct(
        about,
        s.guardianIds,
        title: '${s.firstName} is not on the bus after all',
        body: 'The driver has taken the mark back.',
        link: 'bus:${t.routeId}',
      );
    }
    _news(
      about,
      s.guardianIds,
      title: '${s.firstName} is on the bus',
      body: t.run == TripRun.morning
          ? 'Picked up at ${currentStop(t).name}.'
          : 'On the way home.',
      link: 'bus:${t.routeId}',
    );
  }

  /// The same for getting off on the way home.
  void toggleDropped(Trip t, String studentId) {
    final next = {...t.dropped};
    final dropping = !next.remove(studentId);
    if (dropping) next.add(studentId);
    _save(t.copyWith(dropped: next));
    final s = directory.student(studentId);
    final about = _tickKey(t, studentId, 'off');
    if (!dropping) {
      return _correct(
        about,
        s.guardianIds,
        title: '${s.firstName} is still on the bus',
        body: 'The driver has taken the mark back.',
        link: 'bus:${t.routeId}',
      );
    }
    _news(
      about,
      s.guardianIds,
      title: '${s.firstName} got off the bus',
      body: 'Dropped at ${currentStop(t).name}.',
      link: 'bus:${t.routeId}',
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

  /// Marks riders who were not at the stop, and tells their families.
  void leaveWithout(Trip t, Iterable<String> studentIds) {
    if (studentIds.isEmpty) return;
    _save(t.copyWith(skipped: {...t.skipped, ...studentIds}));
    for (final id in studentIds) {
      final s = directory.student(id);
      _news(
        _tickKey(t, id, 'travel'),
        s.guardianIds,
        title: 'The bus left without ${s.firstName}',
        body: t.run == TripRun.morning
            ? '${s.firstName} was not at ${currentStop(t).name}.'
            : '${s.firstName} was not at the bus when it left school.',
        link: 'bus:${t.routeId}',
      );
    }
  }

  /// A parent or the driver says whether a child is taking this bus. The driver,
  /// the family and the child are told, except whoever said it.
  void setTravelling(
    Trip t,
    String studentId, {
    required bool travelling,
    required String by,
  }) {
    if (t.skipped.contains(studentId) != travelling) return;
    _save(
      t.copyWith(
        skipped: travelling
            ? ({...t.skipped}..remove(studentId))
            : {...t.skipped, studentId},
      ),
    );
    final about = _tickKey(t, studentId, 'travel');
    // Only how it stands now, not every change of mind.
    inbox.withdraw(about);
    final s = directory.student(studentId);
    final how = travelling ? 'taking the bus after all' : 'not taking the bus';
    void tell(Iterable<String> ids, String who, String link) => inbox.notify(
      ids.where((id) => id != by),
      kind: AlertKind.bus,
      title: '$who $how',
      body: 'For the run ${_when(t)}, from ${directory.nameOf(by)}.',
      link: link,
      about: about,
    );
    tell([route(t.routeId).driverId], '${s.name} is', 'riders');
    tell(s.guardianIds, '${s.firstName} is', 'bus:${t.routeId}');
    tell([studentId], 'You are', 'bus:${t.routeId}');
  }

  /// "this morning", "tomorrow morning" or "on Monday morning".
  String _when(Trip t) {
    final part = t.run == TripRun.morning ? 'morning' : 'afternoon';
    return switch (daysBetween(now, t.date)) {
      0 => 'this $part',
      1 => 'tomorrow $part',
      _ => 'on ${_weekdays[t.date.weekday - 1]} $part',
    };
  }

  static const _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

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

  /// Says how late the bus is. Zero is back on time. Everyone still waiting for
  /// it is told.
  void reportDelay(Trip t, int minutes, String reason) {
    if (t.delayMinutes == minutes && t.delayReason == reason) return;
    _save(t.copyWith(delayMinutes: minutes, delayReason: reason));
    final about = '${t.id}/late';
    final link = 'bus:${t.routeId}';
    if (minutes <= 0) {
      return _correct(
        about,
        [
          for (final s in riders(t.routeId)) ...[s.id, ...s.guardianIds],
        ],
        title: 'The bus is back on time',
        body: 'It is no longer running late.',
        link: link,
      );
    }
    _news(
      about,
      [
        for (final s in expected(t)) ...[
          ...s.guardianIds,
          // Whoever is on the bus knows.
          if (!t.boarded.contains(s.id)) s.id,
        ],
      ],
      title: 'Bus running $minutes min late',
      body: reason,
      link: link,
    );
  }

  // Calls for help -----------------------------------------------------------

  /// What nobody in the office has dealt with yet, oldest first.
  List<BusAlarm> openAlarms(String routeId) => [
    for (final a in _alarms)
      if (a.routeId == routeId && a.isOpen) a,
  ];

  /// The last call for help from a route today.
  BusAlarm? lastAlarm(String routeId) => _alarms
      .where((a) => a.routeId == routeId && sameDay(a.at, now))
      .lastOrNull;

  Set<String> get _office => {
    directory.firstWithRole(Role.admin).id,
    directory.firstWithRole(Role.frontDesk).id,
  };

  /// Raises an alarm with the school office straight away. Until somebody there
  /// has dealt with it, more words are added to the same alarm.
  void sos(String routeId, String driverId, String message) {
    final open = openAlarms(routeId).lastOrNull;
    final alarm =
        open?.add(message) ??
        BusAlarm(
          id: newId('sos'),
          routeId: routeId,
          driverId: driverId,
          at: now,
          said: [message],
        );
    commit(
      () => _alarms = open == null
          ? [..._alarms, alarm]
          : replaceWhere(_alarms, (a) => a.id == alarm.id, (_) => alarm),
    );
    inbox.notify(
      _office,
      kind: AlertKind.urgent,
      title: 'Help needed on ${route(routeId).name}',
      body: '${directory.nameOf(driverId)}: $message',
      link: 'transport:$routeId',
      about: alarm.id,
    );
  }

  /// Somebody in the office takes an alarm on. The driver and the rest of the
  /// office are told who.
  void dealWith(String alarmId, {required String by}) {
    final alarm = _alarms.where((a) => a.id == alarmId).firstOrNull;
    if (alarm == null || !alarm.isOpen) return;
    commit(
      () => _alarms = replaceWhere(
        _alarms,
        (a) => a.id == alarmId,
        (a) => a.deal(by, now),
      ),
    );
    final link = 'transport:${alarm.routeId}';
    inbox.markAbout(by, link);
    final who = directory.nameOf(by);
    void tell(Iterable<String> ids, String title, String link) => inbox.notify(
      ids,
      kind: AlertKind.bus,
      title: title,
      body: '${route(alarm.routeId).name}. ${alarm.said.join(' ')}',
      link: link,
      about: '$alarmId/dealt',
    );
    tell([alarm.driverId], '$who has your call for help', 'trip');
    tell(_office.difference({by}), '$who dealt with the call for help', link);
  }

  /// Takes [dealWith] back.
  void reopenAlarm(String alarmId) {
    commit(
      () => _alarms = replaceWhere(
        _alarms,
        (a) => a.id == alarmId,
        (a) => a.reopen(),
      ),
    );
    inbox.withdraw('$alarmId/dealt');
  }

  // --------------------------------------------------------------------------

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

  /// Tells people how something stands now, in place of what they were told
  /// [about] it before.
  void _news(
    String about,
    Iterable<String> personIds, {
    required String title,
    required String body,
    required String link,
  }) {
    inbox
      ..withdraw(about)
      ..notify(
        personIds,
        kind: AlertKind.bus,
        title: title,
        body: body,
        link: link,
        about: about,
      );
  }

  /// Takes back what turned out not to be so. Only those who have read it need
  /// to hear that.
  void _correct(
    String about,
    Iterable<String> personIds, {
    required String title,
    required String body,
    required String link,
  }) => _news(
    about,
    [
      for (final id in personIds)
        if (inbox.forPerson(id).any((a) => a.about == about && a.read)) id,
    ],
    title: title,
    body: body,
    link: link,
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
    final about = '${check.routeId}-${dayKey(check.date)}-check';
    final office = [directory.firstWithRole(Role.admin).id];
    final name = route(check.routeId).name;
    final link = 'transport:${check.routeId}';
    if (check.allClear) {
      return _correct(
        about,
        office,
        title: '$name passed its check',
        body: 'The driver looked again, and all is fine.',
        link: link,
      );
    }
    final failed = [
      for (final e in check.passed.entries)
        if (!e.value) e.key.toLowerCase(),
    ];
    _news(
      about,
      office,
      title: '$name failed its check',
      body: 'Needs attention: ${failed.join(', ')}.',
      link: link,
    );
  }

  @override
  String get key => 'transport';

  @override
  Json toJson() => {
    'trips': [for (final t in _trips.values) t.toJson()],
    'checks': [for (final c in _checks) c.toJson()],
    'alarms': [for (final a in _alarms) a.toJson()],
    'ticks': {for (final e in _ticks.entries) e.key: e.value.toIso8601String()},
  };

  @override
  void restore(Json json) => commit(() {
    _trips = {for (final t in json.list('trips', Trip.fromJson)) t.id: t};
    _checks = json.list('checks', VehicleCheck.fromJson);
    _alarms = json.list('alarms', BusAlarm.fromJson);
    final ticks = json.object('ticks');
    _ticks = {for (final id in ticks.keys) id: ticks.date(id)};
  });
}
