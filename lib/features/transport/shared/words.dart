import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';

extension RunWords on TripRun {
  /// "Morning run".
  String get title => this == TripRun.morning ? 'Morning run' : 'Afternoon run';

  /// The same in the middle of a sentence.
  String get inline => title.toLowerCase();
}

/// A whole number with its thousands marked: `84,212`.
String grouped(int n) => NumberFormat.decimalPattern().format(n);

/// Where a bus is, in a few words: "On the way to Lakeside".
String whereabouts(BuildContext context, Trip trip) {
  final transport = context.read<TransportStore>();
  final fmt = context.fmt;
  final stop = transport.currentStop(trip);
  return switch (trip.state) {
    TripState.running when trip.moving => 'On the way to ${stop.name}',
    TripState.running => 'At ${stop.name}',
    TripState.waiting =>
      '${lateLeaving(transport, trip) ? 'Was due to leave' : 'Leaves'} '
          '${stop.name} at ${fmt.minute(transport.timeAt(trip, stop))}',
    TripState.finished => switch ((trip.run, trip.finishedAt)) {
      (_, null) => 'Finished',
      (TripRun.morning, final at?) => 'Reached school at ${fmt.time(at)}',
      (TripRun.afternoon, final at?) => 'Finished at ${fmt.time(at)}',
    },
  };
}

/// Whether a bus should have set off by now, and has not.
bool lateLeaving(TransportStore transport, Trip trip) =>
    trip.state == TripState.waiting &&
    transport.minutesTo(trip, transport.currentStop(trip).id) == null;

/// "10 min late: Traffic", or null when the bus is on time.
String? delayWords(Trip trip) => trip.delayMinutes <= 0
    ? null
    : trip.delayReason.isEmpty
    ? '${Fmt.minutes(trip.delayMinutes)} late'
    : '${Fmt.minutes(trip.delayMinutes)} late: ${trip.delayReason}';

/// "The bus left without Leo at 7:28 am", for a rider who was not at [stop].
String leftWithout(BuildContext context, Trip trip, BusStop stop, String who) =>
    [
      'The bus left without $who',
      if (context.read<TransportStore>().leftAt(trip, stop) case final at?)
        'at ${context.fmt.time(at)}',
    ].join(' ');

/// Where a rider got on or gets off, or why they are not coming, under their
/// name: "From Lakeside, 7:28 am".
String rideWords(BuildContext context, Trip trip, Student rider) {
  final transport = context.read<TransportStore>();
  final fmt = context.fmt;
  String at(String how, BusStop? stop, DateTime? time) => [
    '$how ${stop?.name ?? 'another stop'}',
    if (time != null) fmt.time(time),
  ].join(', ');
  final id = rider.id;
  if (transport.gotOffStop(trip, id) case final off?) {
    return at('At', off, transport.gotOffAt(trip, id));
  }
  final own = transport.route(trip.routeId).stop(rider.stopId);
  final aboard = trip.boarded.contains(id);
  if (aboard && trip.run == TripRun.morning) {
    return at(
      'From',
      transport.gotOnStop(trip, id),
      transport.gotOnAt(trip, id),
    );
  }
  // Their stop is on another route by now.
  if (own == null) return aboard ? 'On the bus' : 'Uses another bus now';
  if (aboard && transport.hasLeft(trip, own)) {
    return 'Still on after ${own.name}';
  }
  final away = transport.whyAway(trip, rider);
  return '${aboard ? 'To ' : ''}${own.name}, '
      '${away?.toLowerCase() ?? fmt.minute(transport.timeAt(trip, own))}';
}

/// The buses as they are now. Which run comes next, where a bus is and how long
/// it takes follow from the time as well, so this keeps up with both.
TransportStore watchBuses(BuildContext context) {
  context.watch<SchoolClock>();
  return context.watch<TransportStore>();
}

/// Sorts routes and trips out for a driver: today's two runs, and which is next.
extension DriverRuns on TransportStore {
  /// The run a driver should be looking at. Null at a weekend, when there is
  /// none.
  Trip? runToShow(String routeId) =>
      isSchoolDay(now) || liveTrip(routeId).state == TripState.running
      ? liveTrip(routeId)
      : null;
}
