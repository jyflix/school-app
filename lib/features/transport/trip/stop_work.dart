import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/data.dart';

/// What there is to do at the stop a trip is at, or is driving to.
class StopWork {
  StopWork._(
    this._transport,
    this.trip,
    this.stop,
    this.riders, {
    required this.boarding,
  });

  factory StopWork.of(BuildContext context, Trip trip) {
    final transport = context.read<TransportStore>();
    final stop = transport.currentStop(trip);
    final atSchool = stop.id == transport.route(trip.routeId).stops.last.id;
    final everyone = transport.ridersOf(trip);
    if (trip.run == TripRun.afternoon && !atSchool) {
      // Whoever is still on at the last stop gets off there too.
      final last = transport.isLastStop(trip);
      return StopWork._(transport, trip, stop, [
        for (final s in everyone)
          if (trip.dropped.contains(s.id)
              ? transport.gotOffStop(trip, s.id)?.id == stop.id
              : trip.boarded.contains(s.id) && (last || s.stopId == stop.id))
            s,
      ], boarding: false);
    }
    if (trip.run == TripRun.morning && atSchool) {
      return StopWork._(transport, trip, stop, const [], boarding: false);
    }
    return StopWork._(transport, trip, stop, [
      for (final s in everyone)
        if (atSchool ||
            s.stopId == stop.id ||
            transport.gotOnStop(trip, s.id)?.id == stop.id)
          s,
    ], boarding: true);
  }

  final TransportStore _transport;
  final Trip trip;
  final BusStop stop;

  /// Who gets on or off here, by name.
  final List<Student> riders;

  /// Getting on rather than off.
  final bool boarding;

  bool done(Student s) =>
      (boarding ? trip.boarded : trip.dropped).contains(s.id);

  int get doneCount => riders.where(done).length;

  /// Why a rider is not expected to get on here. Whoever gets off was on board.
  String? whyAway(Student s) => boarding ? _transport.whyAway(trip, s) : null;

  /// Those the driver should expect here: everyone but the ones known to be away.
  List<Student> get expected => [
    for (final s in riders)
      if (whyAway(s) == null) s,
  ];

  /// Those expected who have not been ticked.
  List<Student> get missing => [
    for (final s in expected)
      if (!done(s)) s,
  ];

  /// Whoever else could get on or off here, although their stop is another one.
  /// Those the bus left without come first.
  List<Student> get others {
    if (!boarding && trip.run == TripRun.morning) return const [];
    final here = {for (final s in riders) s.id};
    final all = boarding
        ? [
            for (final s in _transport.ridersOf(trip))
              if (!trip.boarded.contains(s.id)) s,
          ]
        : _transport.onBoard(trip);
    return [
      for (final left in [true, false])
        for (final s in all)
          if (!here.contains(s.id) && trip.left.contains(s.id) == left) s,
    ];
  }
}
