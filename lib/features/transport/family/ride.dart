import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../shared/words.dart';

/// How things stand between a bus and one rider's stop. Each needs a different
/// answer to "when does it come?".
enum RideStage {
  /// No more runs today, so the next is another day's.
  nextDay,

  /// The run has not started.
  waiting,

  /// The bus should have been at the stop by now, and has not set off.
  overdue,

  /// On its way to the stop.
  coming,

  /// At the stop now.
  here,

  /// Past the stop, with school still to come.
  riding,

  /// Waiting outside school at the end of the morning run.
  atSchool,

  /// Past the stop on the way home.
  passed,
}

/// One rider's bus, right now.
class Ride {
  const Ride({
    required this.transport,
    required this.rider,
    required this.route,
    required this.stop,
    required this.trip,
    required this.stage,
    this.minutes,
  });

  final TransportStore transport;
  final Student rider;
  final BusRoute route;

  /// Where the rider gets on in the morning and off in the afternoon.
  final BusStop stop;

  /// The run worth showing: the one on the road, else the next one.
  final Trip trip;
  final RideStage stage;

  /// Until the bus reaches the stop, or school once the rider is on it. Only set
  /// while the bus is on the road.
  final int? minutes;

  bool get morning => trip.run == TripRun.morning;
  bool get live => trip.state == TripState.running;

  /// Null for a student who does not take the bus.
  static Ride? of(BuildContext context, Student rider) {
    final transport = context.watch<TransportStore>();
    final route = transport.routeOfStudent(rider.id);
    final stop = route?.stop(rider.stopId);
    if (route == null || stop == null) return null;
    final now = context.watch<SchoolClock>().now;
    final trip = transport.tripAhead(route.id);
    Ride ride(RideStage stage, [int? minutes]) => Ride(
      transport: transport,
      rider: rider,
      route: route,
      stop: stop,
      trip: trip,
      stage: stage,
      minutes: minutes,
    );

    if (!sameDay(trip.date, now)) return ride(RideStage.nextDay);
    final minutes = transport.minutesTo(trip, stop.id);
    if (trip.state != TripState.running) {
      return ride(minutes == null ? RideStage.overdue : RideStage.waiting);
    }
    if (minutes != null) {
      final standing =
          transport.currentStop(trip).id == stop.id && !trip.moving;
      return ride(standing ? RideStage.here : RideStage.coming, minutes);
    }
    if (trip.run == TripRun.afternoon) return ride(RideStage.passed);
    final school = transport.minutesTo(trip, route.stops.last.id);
    return ride(
      transport.isLastStop(trip) && !trip.moving
          ? RideStage.atSchool
          : RideStage.riding,
      school,
    );
  }

  /// Where the bus is heading as far as the rider is concerned: their stop until
  /// they are on it, then school.
  BusStop get goal => switch (stage) {
    RideStage.riding || RideStage.atSchool => route.stops.last,
    _ => stop,
  };

  /// The line above the big answer.
  String lead(BuildContext context) {
    final toStop = morning ? 'Comes to' : 'Reaches';
    return switch (stage) {
      RideStage.nextDay =>
        '${_sentence(context.fmt.dayInline(trip.date))} at ${stop.name}',
      RideStage.waiting when lateLeaving(transport, trip) =>
        'Due at ${stop.name} at',
      RideStage.waiting => '$toStop ${stop.name} at',
      RideStage.overdue => 'Was due at ${stop.name} at',
      RideStage.coming => '$toStop ${stop.name} in',
      RideStage.here => 'At ${stop.name}',
      RideStage.passed => 'From ${stop.name}',
      RideStage.riding => 'Reaches school in',
      RideStage.atSchool => 'The bus is',
    };
  }

  /// The big answer itself.
  String answer(BuildContext context) => switch (stage) {
    RideStage.nextDay ||
    RideStage.waiting ||
    RideStage.overdue => context.fmt.minute(transport.timeAt(trip, stop)),
    RideStage.coming || RideStage.riding =>
      (minutes ?? 0) < 1 ? 'Any moment' : Fmt.minutes(minutes!),
    RideStage.here => 'Here now',
    RideStage.atSchool => 'At school',
    RideStage.passed => 'Has left',
  };

  /// The line under it.
  String detail(BuildContext context) {
    final fmt = context.fmt;
    return switch (stage) {
      RideStage.nextDay
          when transport.neverRan(
            transport.trip(route.id, TripRun.afternoon),
          ) =>
        'There is no more news of today’s bus.',
      RideStage.nextDay => 'No more buses today.',
      RideStage.waiting when lateLeaving(transport, trip) =>
        '${whereabouts(context, trip)}.',
      RideStage.waiting => switch (transport.minutesTo(trip, stop.id)!) {
        < 60 && final wait => 'In ${Fmt.minutes(wait)}. ${_leaves(fmt)}',
        _ => _leaves(fmt),
      },
      RideStage.overdue => 'The bus has not set off yet.',
      RideStage.here => 'Since ${fmt.minute(transport.timeAt(trip, stop))}',
      RideStage.atSchool =>
        'Since ${fmt.minute(transport.timeAt(trip, route.stops.last))}',
      _ => whereabouts(context, trip),
    };
  }

  String _leaves(Fmt fmt) {
    final first = morning ? route.stops.first : route.stops.last;
    return 'It leaves ${first.name} at ${fmt.minute(transport.timeAt(trip, first))}.';
  }

  static String _sentence(String s) => s[0].toUpperCase() + s.substring(1);
}
