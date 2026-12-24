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

/// Watches everything [TransportStore.whyAway] looks at.
void watchAway(BuildContext context) {
  context
    ..watch<AttendanceStore>()
    ..watch<FrontDeskStore>();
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
