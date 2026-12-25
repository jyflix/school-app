import '../models/models.dart';
import 'attendance_store.dart';
import 'bus_alarms.dart';
import 'bus_riders.dart';
import 'bus_times.dart';
import 'directory_store.dart';
import 'front_desk_store.dart';
import 'inbox_store.dart';
import 'store.dart';

/// Bus routes, live trips, calls for help and vehicle checks.
class TransportStore extends SchoolStore with AlarmRecords {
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
       _checks = [...checks] {
    // Who is on a bus, and where a student is, follow from these two as well.
    attendance.addListener(notifyListeners);
    frontDesk.addListener(notifyListeners);
  }

  @override
  final DirectoryStore directory;
  @override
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

  /// When and where riders got on and off, when the bus got to each stop and
  /// left it, and when somebody is known to have heard news. See [tickOn],
  /// [timeAt] and [_news].
  Map<String, ({DateTime at, String? stopId})> _ticks = {};

  @override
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
      clock.minuteOfDay > stopsFor(trip).last.minuteOn(trip.run) + 60;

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

  /// When the bus really got to a stop, if that was today.
  DateTime? reachedAt(Trip trip, BusStop stop) =>
      _ticks[_stopKey(trip, stop, 'at')]?.at;

  /// When it left again.
  DateTime? leftAt(Trip trip, BusStop stop) =>
      _ticks[_stopKey(trip, stop, 'from')]?.at;

  static String _stopKey(Trip t, BusStop stop, String what) =>
      '${t.id}/$what/${stop.id}';

  // Driving ------------------------------------------------------------------

  void start(String routeId, TripRun run) {
    final t = trip(routeId, run);
    if (t.state != TripState.waiting) return;
    _note(_stopKey(t, stopsFor(t).first, 'at'));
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
    _note(_stopKey(t, currentStop(t), 'from'));
    final next = t.copyWith(
      stopIndex: t.stopIndex + 1,
      moving: true,
      departedAt: now,
    );
    _save(next);
    final stop = currentStop(next);
    final morning = t.run == TripRun.morning;
    _tellGuardians(
      // In the morning it matters to those still waiting for it, and on the way
      // home to those who are on it.
      (morning ? expected(t) : onBoard(t)).where(
        (s) => s.stopId == stop.id && !(morning && t.boarded.contains(s.id)),
      ),
      title: 'Bus is one stop away',
      body: 'Heading to ${stop.name} now.',
      routeId: t.routeId,
    );
  }

  void arrive(Trip t) {
    if (!t.moving) return;
    _note(_stopKey(t, currentStop(t), 'at'));
    _save(t.copyWith(moving: false));
  }

  /// Ticks a rider on, or takes the tick back. What the family said about them
  /// stays, in case it was the wrong name.
  void toggleBoarded(Trip t, String studentId) {
    if (t.boarded.contains(studentId)) return _takeOff(t, studentId);
    final next = t.copyWith(
      boarded: {...t.boarded, studentId},
      left: {...t.left}..remove(studentId),
    );
    _save(next);
    // The bus did not leave without them, then.
    inbox.withdraw(_tickKey(t, studentId, 'left'));
    final s = directory.student(studentId);
    final stop = gotOnStop(next, studentId) ?? tickStop(t, on: true);
    _news(
      _tickKey(t, studentId, 'on'),
      s.guardianIds,
      title: '${s.firstName} is on the bus',
      body: t.run == TripRun.morning
          ? 'Picked up at ${stop.name}.'
          : 'On the way home.',
      link: 'bus:${t.routeId}',
    );
  }

  /// A rider was never on the bus, whatever had been ticked. If it has gone from
  /// where they get on, it has gone without them.
  void _takeOff(Trip t, String studentId) {
    final next = t.copyWith(
      boarded: {...t.boarded}..remove(studentId),
      dropped: {...t.dropped}..remove(studentId),
    );
    _save(next);
    final s = directory.student(studentId);
    final about = _tickKey(t, studentId, 'on');
    inbox.withdraw(_tickKey(t, studentId, 'off'));
    // Nobody was waiting for one who is known to be somewhere else.
    final stop = whyAway(next, s) == null ? boardingStop(t, s) : null;
    if (stop != null && hasLeft(t, stop)) {
      inbox.withdraw(about);
      return leaveWithout(next, [studentId], ticked: true);
    }
    _correct(
      about,
      s.guardianIds,
      title: '${s.firstName} is not on the bus after all',
      body: 'The driver has taken the mark back.',
      link: 'bus:${t.routeId}',
    );
  }

  /// The same for getting off on the way home.
  void toggleDropped(Trip t, String studentId) {
    final dropped = {...t.dropped};
    final dropping = !dropped.remove(studentId);
    if (dropping) dropped.add(studentId);
    final next = t.copyWith(dropped: dropped);
    _save(next);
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
    final stop = gotOffStop(next, studentId) ?? tickStop(t, on: false);
    _news(
      about,
      s.guardianIds,
      title: '${s.firstName} got off the bus',
      body: 'Dropped at ${stop.name}.',
      link: 'bus:${t.routeId}',
    );
  }

  /// [toggleBoarded], and remembers when and where: at the stop of [tickStop],
  /// unless it was [at] an earlier one and is only ticked now.
  void tickOn(Trip t, String studentId, {BusStop? at}) {
    if (!t.boarded.contains(studentId)) {
      _noteTick(t, studentId, 'on', at ?? tickStop(t, on: true));
    }
    toggleBoarded(t, studentId);
  }

  /// [toggleDropped], and remembers the same.
  void tickOff(Trip t, String studentId, {BusStop? at}) {
    if (!t.dropped.contains(studentId)) {
      _noteTick(t, studentId, 'off', at ?? tickStop(t, on: false));
    }
    toggleDropped(t, studentId);
  }

  /// When a rider got on. Null when they have not, or nobody noted the time.
  DateTime? gotOnAt(Trip t, String studentId) => t.boarded.contains(studentId)
      ? _ticks[_tickKey(t, studentId, 'on')]?.at
      : null;

  /// When a rider got off. In the morning that is when the bus reached school.
  DateTime? gotOffAt(Trip t, String studentId) => !t.dropped.contains(studentId)
      ? null
      : t.run == TripRun.morning
      ? t.finishedAt
      : _ticks[_tickKey(t, studentId, 'off')]?.at;

  /// Where a rider got on: where they always do, unless something else was
  /// noted. Null when they have not.
  BusStop? gotOnStop(Trip t, String studentId) => t.boarded.contains(studentId)
      ? _stopNoted(t, studentId, 'on') ??
            boardingStop(t, directory.student(studentId))
      : null;

  /// The same for where they got off.
  BusStop? gotOffStop(Trip t, String studentId) => t.dropped.contains(studentId)
      ? _stopNoted(t, studentId, 'off') ??
            leavingStop(t, directory.student(studentId))
      : null;

  BusStop? _stopNoted(Trip t, String studentId, String way) =>
      route(t.routeId).stop(_ticks[_tickKey(t, studentId, way)]?.stopId);

  String _tickKey(Trip t, String studentId, String way) =>
      '${t.id}/$studentId/$way';

  /// They were on or off by the time the bus left the stop.
  void _noteTick(Trip t, String studentId, String way, BusStop stop) => _note(
    _tickKey(t, studentId, way),
    at: leftAt(t, stop) ?? now,
    stopId: stop.id,
  );

  /// Only today's notes are worth keeping.
  void _note(String key, {DateTime? at, String? stopId}) => _ticks = {
    for (final e in _ticks.entries)
      if (sameDay(e.value.at, now)) e.key: e.value,
    key: (at: at ?? now, stopId: stopId),
  };

  /// Marks riders who were not where they get on, and tells their families.
  /// [ticked] when the driver had marked them as on the bus until now.
  void leaveWithout(
    Trip t,
    Iterable<String> studentIds, {
    bool ticked = false,
  }) {
    if (studentIds.isEmpty) return;
    _save(t.copyWith(left: {...t.left, ...studentIds}));
    for (final id in studentIds) {
      final s = directory.student(id);
      final stop = boardingStop(t, s) ?? currentStop(t);
      final morning = t.run == TripRun.morning;
      final at = leftAt(t, stop);
      _news(
        _tickKey(t, id, 'left'),
        s.guardianIds,
        title: 'The bus left without ${s.firstName}',
        body: ticked && at != null
            ? 'It left ${morning ? stop.name : 'school'} at ${clockTime(at)}. '
                  'The driver had marked ${s.firstName} as on the bus by mistake.'
            : morning
            ? '${s.firstName} was not at ${stop.name}.'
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
    // Who has read what is replaced here must also hear if it is taken back.
    for (final id in personIds) {
      if (_hasRead(id, about)) _note('$about/heard/$id');
    }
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

  bool _hasRead(String personId, String about) =>
      inbox.forPerson(personId).any((a) => a.about == about && a.read);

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
        if (_hasRead(id, about) || _ticks.containsKey('$about/heard/$id')) id,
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
    'alarms': alarmsToJson(),
    'ticks': {
      for (final e in _ticks.entries) e.key: e.value.at.toIso8601String(),
    },
    'tickStops': {for (final e in _ticks.entries) e.key: ?e.value.stopId},
  };

  @override
  void restore(Json json) => commit(() {
    _trips = {for (final t in json.list('trips', Trip.fromJson)) t.id: t};
    _checks = json.list('checks', VehicleCheck.fromJson);
    restoreAlarms(json);
    final ticks = json.object('ticks');
    final stops = json.object('tickStops');
    _ticks = {
      for (final id in ticks.keys)
        id: (at: ticks.date(id), stopId: stops.strOr(id)),
    };
  });
}
