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

/// When a stop is due on a trip, in minutes after midnight, delay included.
int dueAt(Trip trip, BusStop stop) =>
    (trip.run == TripRun.morning ? stop.morning : stop.afternoon) +
    trip.delayMinutes;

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
      'Leaves ${stop.name} at ${fmt.minute(dueAt(trip, stop))}',
    TripState.finished => switch ((trip.run, trip.finishedAt)) {
      (_, null) => 'Finished',
      (TripRun.morning, final at?) => 'Reached school at ${fmt.time(at)}',
      (TripRun.afternoon, final at?) => 'Finished at ${fmt.time(at)}',
    },
  };
}

/// "10 min late: Traffic", or null when the bus is on time.
String? delayWords(Trip trip) => trip.delayMinutes <= 0
    ? null
    : trip.delayReason.isEmpty
    ? '${Fmt.minutes(trip.delayMinutes)} late'
    : '${Fmt.minutes(trip.delayMinutes)} late: ${trip.delayReason}';

/// Why a rider is not expected on a trip, or null when they are.
///
/// Besides what the driver and the family have said, this knows who the school
/// has marked absent and who was collected early. Watch the attendance and front
/// desk stores in a `build` that calls it.
String? whyAway(BuildContext context, Trip trip, Student rider) {
  if (trip.boarded.contains(rider.id)) return null;
  if (trip.skipped.contains(rider.id)) return 'Not travelling';
  final attendance = context.read<AttendanceStore>();
  if (trip.run == TripRun.morning) {
    return attendance.isExcused(rider.id, trip.date) ? 'On leave today' : null;
  }
  if (attendance.standing(rider.id, trip.date)
      case AttendanceMark.absent || AttendanceMark.excused) {
    return 'Not at school today';
  }
  final collected = context
      .read<FrontDeskStore>()
      .passes(studentId: rider.id)
      .any((p) => p.state == PassState.used && sameDay(p.pickupAt, trip.date));
  return collected ? 'Collected early' : null;
}

/// Today's calls for help from a route, as they reached [reader] in the office.
/// Newest first.
List<AppAlert> alarmsFrom(InboxStore inbox, String routeId, Person reader) => [
  for (final a in inbox.forPerson(reader.id))
    if (a.kind == AlertKind.urgent &&
        a.link == 'transport:$routeId' &&
        sameDay(a.at, inbox.now))
      a,
];

/// Watches everything [whyAway] looks at.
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

  /// Families of everyone on a route, each counted once.
  int familiesOn(String routeId) =>
      {for (final s in riders(routeId)) ...s.guardianIds}.length;
}
