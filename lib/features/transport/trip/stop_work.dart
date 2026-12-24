import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/data.dart';
import '../shared/words.dart';

/// What there is to do at the stop a trip is at, or is driving to.
class StopWork {
  StopWork._(this.trip, this.stop, this.riders, {required this.boarding});

  factory StopWork.of(BuildContext context, Trip trip) {
    final transport = context.read<TransportStore>();
    final stop = transport.currentStop(trip);
    final atSchool = stop.id == transport.route(trip.routeId).stops.last.id;
    final everyone = transport.riders(trip.routeId);
    if (trip.run == TripRun.afternoon && !atSchool) {
      // Whoever is still on at the last stop gets off there too.
      final last = transport.isLastStop(trip);
      return StopWork._(trip, stop, [
        for (final s in everyone)
          if (trip.boarded.contains(s.id) &&
              (s.stopId == stop.id || (last && !trip.dropped.contains(s.id))))
            s,
      ], boarding: false);
    }
    if (trip.run == TripRun.morning && atSchool) {
      return StopWork._(trip, stop, const [], boarding: false);
    }
    return StopWork._(trip, stop, [
      for (final s in everyone)
        if (atSchool || s.stopId == stop.id) s,
    ], boarding: true);
  }

  final Trip trip;
  final BusStop stop;

  /// Who gets on or off here, by name.
  final List<Student> riders;

  /// Getting on rather than off.
  final bool boarding;

  bool done(Student s) =>
      (boarding ? trip.boarded : trip.dropped).contains(s.id);

  int get doneCount => riders.where(done).length;

  /// Those the driver should expect here: everyone but the ones known to be away.
  List<Student> expected(BuildContext context) => [
    for (final s in riders)
      if (!boarding || whyAway(context, trip, s) == null) s,
  ];

  /// Those expected who have not been ticked.
  List<Student> missing(BuildContext context) => [
    for (final s in expected(context))
      if (!done(s)) s,
  ];
}

/// The children on the bus right now.
List<Student> onBoard(TransportStore transport, Trip trip) => [
  for (final s in transport.riders(trip.routeId))
    if (trip.boarded.contains(s.id) && !trip.dropped.contains(s.id)) s,
];
