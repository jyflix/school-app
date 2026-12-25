import 'dart:math' as math;

import '../models/models.dart';
import 'transport_store.dart';

/// The one answer to when a bus reaches a stop.
extension BusTimes on TransportStore {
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
        stops[index].minuteOn(trip.run) + trip.delayMinutes - minute;
    if (trip.state == TripState.waiting) {
      final wait = timetable + daysBetween(now, trip.date) * 24 * 60;
      return wait < 0 ? null : wait;
    }
    if (index < trip.stopIndex) return null;
    if (index == trip.stopIndex && !trip.moving) return 0;
    final here = stops[trip.stopIndex].minuteOn(trip.run);
    final leg = trip.moving && trip.stopIndex > 0
        ? here - stops[trip.stopIndex - 1].minuteOn(trip.run)
        : 0;
    final left = leg * (1 - legProgress(trip));
    // How long it takes from where the bus is.
    final ahead = stops[index].minuteOn(trip.run) - here + left;
    final early = here - left - minute;
    final boarding =
        trip.stopIndex == 0 && early <= TransportStore.boardingMinutes;
    // A bus that left ahead of its time gets there ahead of it as well, but for
    // the delay. One that is behind already has some of the delay behind it.
    final wait = early > 0 && !boarding
        ? ahead + trip.delayMinutes
        : math.max(ahead, timetable);
    return wait.ceil();
  }

  /// Where a bus on the road is: "North route, next stop Lakeside".
  String position(Trip trip) =>
      '${route(trip.routeId).name}, ${trip.moving ? 'next stop' : 'at'} '
      '${currentStop(trip).name}';

  /// The minute of the day at which the bus got to a stop, or will.
  int timeAt(Trip trip, BusStop stop) {
    if (reachedAt(trip, stop) case final at?) {
      return at.hour * 60 + at.minute;
    }
    final wait = trip.state == TripState.running
        ? minutesTo(trip, stop.id)
        : null;
    return wait == null
        ? stop.minuteOn(trip.run) + trip.delayMinutes
        : clock.minuteOfDay + wait;
  }
}
