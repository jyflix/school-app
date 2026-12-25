import '../models/models.dart';
import 'transport_store.dart';
import 'whereabouts.dart';

/// The one answer to who is on a run, and why somebody is not.
extension BusRiders on TransportStore {
  /// Why a rider is not expected on a trip, or null when they are. Everything
  /// that depends on who is on a bus asks this: the driver's list, the family's
  /// pages and every notification.
  ///
  /// It reads the register and the front desk as well. The store says so when
  /// either changes, so a `build` need only watch the store.
  String? whyAway(Trip trip, Student rider) {
    if (trip.boarded.contains(rider.id)) return null;
    final morning = trip.run == TripRun.morning;
    if (trip.left.contains(rider.id)) {
      return morning ? 'Not at the stop' : 'Not at the bus';
    }
    if (trip.skipped.contains(rider.id)) return 'Not travelling';
    final leave = sameDay(trip.date, now)
        ? 'On leave today'
        : 'On leave that day';
    if (morning) {
      return attendance.isExcused(rider.id, trip.date) ? leave : null;
    }
    return switch (whereabouts(rider.id, on: trip.date)) {
      Collected() => 'Collected early',
      SentHome() => 'Sent home',
      Away() when attendance.markFor(rider.id, trip.date) == null => leave,
      Away() => 'Not at school today',
      OnBus(trip: Trip(run: .afternoon)) || OffBus() => 'On another bus',
      _ => _awaited(rider.id, trip.date) == null ? null : 'Being collected',
    };
  }

  /// The gate pass that takes a child home on a day, used or not. One they have
  /// come back from does not.
  GatePass? collection(String studentId, DateTime date) =>
      switch (whereabouts(studentId, on: date)) {
        Collected(:final pass) => pass,
        _ => _awaited(studentId, date),
      };

  /// A pass somebody is still to come with. One that nobody came with for an
  /// hour no longer keeps a child off the bus.
  GatePass? _awaited(String studentId, DateTime date) => frontDesk
      .passes(studentId: studentId)
      .where(
        (p) =>
            p.state == PassState.active &&
            sameDay(p.pickupAt, date) &&
            now.difference(p.pickupAt) < const Duration(hours: 1),
      )
      .firstOrNull;

  /// Whether a child will still be at school at [minute] of a day. Being
  /// collected early or sent home ends it for them.
  bool staysUntil(String studentId, DateTime date, int minute) {
    final leaves = switch (whereabouts(studentId, on: date)) {
      Collected(:final at) || SentHome(:final at) => at,
      _ => collection(studentId, date)?.pickupAt,
    };
    return leaves == null || minute < leaves.hour * 60 + leaves.minute;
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

  /// Where a rider gets on: at their own stop in the morning, and at school on
  /// the way home. Null for someone whose stop is on another route by now.
  BusStop? boardingStop(Trip trip, Student rider) =>
      _end(trip, rider, .morning);

  /// Where a rider gets off again.
  BusStop? leavingStop(Trip trip, Student rider) =>
      _end(trip, rider, .afternoon);

  /// The end of the ride that is a rider's own stop on [run], and school on the
  /// other one.
  BusStop? _end(Trip trip, Student rider, TripRun run) {
    final route = this.route(trip.routeId);
    return trip.run == run ? route.stop(rider.stopId) : route.stops.last;
  }

  /// Whether the bus has been at a stop and gone.
  bool hasLeft(Trip trip, BusStop stop) =>
      stopsFor(trip).indexWhere((s) => s.id == stop.id) < trip.stopIndex;

  /// The stop a tick is about when it is made now: the one the bus is at, or has
  /// just left. Nobody gets on at school in the morning, and everybody does on
  /// the way home.
  BusStop tickStop(Trip trip, {required bool on}) {
    final stops = stopsFor(trip);
    if (on && trip.run == TripRun.afternoon) return stops.first;
    final gone = trip.moving || (on && isLastStop(trip));
    return stops[gone ? trip.stopIndex - 1 : trip.stopIndex];
  }

  /// Where a rider may have got on by now, or off: the stop of [tickStop], and
  /// their usual one if the bus has gone from there.
  List<BusStop> placesSoFar(Trip trip, Student rider, {required bool on}) {
    final here = tickStop(trip, on: on);
    final usual = on ? boardingStop(trip, rider) : leavingStop(trip, rider);
    return [
      here,
      if (usual != null && usual.id != here.id && hasLeft(trip, usual)) usual,
    ];
  }
}
