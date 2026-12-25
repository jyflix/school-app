import '../models/models.dart';
import 'transport_store.dart';

/// The one answer to who is on a run, and why somebody is not.
extension BusRiders on TransportStore {
  /// Why a rider is not expected on a trip, or null when they are. Everything
  /// that depends on who is on a bus asks this: the driver's list, the family's
  /// pages and every notification.
  ///
  /// It reads the attendance and front desk stores too, so watch those as well
  /// in a `build` that calls it.
  String? whyAway(Trip trip, Student rider) {
    if (trip.boarded.contains(rider.id)) return null;
    final morning = trip.run == TripRun.morning;
    if (trip.left.contains(rider.id)) {
      return morning ? 'Not at the stop' : 'Not at the bus';
    }
    if (trip.skipped.contains(rider.id)) return 'Not travelling';
    final today = sameDay(trip.date, now);
    if (morning) {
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

  /// Whether a child will still be at school at [minute] of a day. Being
  /// collected early ends it for them.
  bool staysUntil(String studentId, DateTime date, int minute) {
    final pass = collection(studentId, date);
    if (pass == null) return true;
    final leaves = pass.usedAt ?? pass.pickupAt;
    return minute < leaves.hour * 60 + leaves.minute;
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
