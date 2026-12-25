import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';

/// Something a driver can put right about a rider at any moment of a run, when
/// it was not as they ticked it at the stop.
class Correction {
  const Correction._(
    this.rider,
    this.words,
    this.short,
    this.icon, {
    required this.boarding,
    this.at,
  });

  /// They were never on the bus, whatever was ticked.
  factory Correction.never(Student rider) => Correction._(
    rider,
    '${rider.firstName} is not on the bus',
    'Not here',
    Symbols.person_off_rounded,
    boarding: true,
  );

  factory Correction._gotOn(Student rider, BusStop at) => Correction._(
    rider,
    '${rider.firstName} got on at ${at.name}',
    'Got on',
    Symbols.login_rounded,
    boarding: true,
    at: at,
  );

  factory Correction._gotOff(Student rider, BusStop at) => Correction._(
    rider,
    '${rider.firstName} got off at ${at.name}',
    'Got off',
    Symbols.logout_rounded,
    boarding: false,
    at: at,
  );

  factory Correction._stillOn(Student rider) => Correction._(
    rider,
    '${rider.firstName} is still on the bus',
    'Still on',
    Symbols.undo_rounded,
    boarding: false,
  );

  /// Everything that can be put right about a rider while a run is on, the
  /// likeliest first.
  static List<Correction> of(TransportStore transport, Trip trip, Student s) {
    if (trip.dropped.contains(s.id)) return [Correction._stillOn(s)];
    if (!trip.boarded.contains(s.id)) {
      return [
        for (final stop in transport.placesSoFar(trip, s, on: true))
          Correction._gotOn(s, stop),
      ];
    }
    // In the morning everyone gets off at school together.
    if (trip.run == TripRun.morning) return [Correction.never(s)];
    final school = transport.route(trip.routeId).stops.last;
    final off = [
      for (final stop in transport.placesSoFar(trip, s, on: false).reversed)
        if (stop.id != school.id) Correction._gotOff(s, stop),
    ];
    // Someone still on after their own stop most likely got off there unseen.
    final own = transport.leavingStop(trip, s);
    return own != null && transport.hasLeft(trip, own)
        ? [...off, Correction.never(s)]
        : [Correction.never(s), ...off];
  }

  final Student rider;

  /// The whole sentence: "Leo got on at Lakeside".
  final String words;

  /// The same beside the name.
  final String short;
  final IconData icon;

  /// Whether it is about getting on, rather than off.
  final bool boarding;

  /// Where, for somebody who did get on or off.
  final BusStop? at;

  /// Puts it right, and offers to take that back.
  void make(BuildContext context, Trip trip) {
    final transport = context.read<TransportStore>();
    final id = rider.id;
    Trip now() => transport.trip(trip.routeId, trip.run, date: trip.date);
    bool ticked() => (boarding ? now().boarded : now().dropped).contains(id);
    void tick(BusStop? at) => boarding
        ? transport.tickOn(now(), id, at: at)
        : transport.tickOff(now(), id, at: at);

    final before = ticked();
    final was = boarding
        ? transport.gotOnStop(now(), id)
        : transport.gotOffStop(now(), id);
    tick(at);
    Toast.show(
      context,
      words,
      icon: icon,
      action: 'Undo',
      onAction: () {
        // Not once it has been put right in some other way, or the run is over.
        if (now().state != TripState.running || ticked() == before) return;
        tick(was);
      },
    );
  }
}
