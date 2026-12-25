import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../shared/words.dart';

/// What is known about one rider on a run, and no more than that.
class RiderStatus {
  const RiderStatus(this.title, this.detail, this.icon, this.tone);

  final String title;
  final String detail;
  final IconData icon;
  final Tone tone;

  /// [self] when the reader is the rider.
  static RiderStatus of(
    BuildContext context,
    Trip trip,
    Student rider, {
    required bool self,
  }) {
    final transport = context.read<TransportStore>();
    final fmt = context.fmt;
    final who = self ? 'You' : rider.firstName;
    final is_ = self ? 'You are' : '${rider.firstName} is';
    final them = self ? 'you' : rider.firstName;
    final morning = trip.run == TripRun.morning;
    final stop = transport.route(trip.routeId).stop(rider.stopId);
    final place = stop?.name ?? 'the stop';

    if (trip.dropped.contains(rider.id)) {
      final at = transport.gotOffAt(trip, rider.id);
      if (morning) {
        return RiderStatus(
          '$who took the bus to school',
          at == null ? 'It has arrived.' : 'It arrived at ${fmt.time(at)}.',
          Symbols.school_rounded,
          Tone.good,
        );
      }
      final off = transport.gotOffStop(trip, rider.id) ?? stop;
      // Where they are is what matters when it is not where they always are.
      if (off != null && off.id != stop?.id) {
        return RiderStatus(
          '$who got off at ${off.name}',
          'At ${fmt.time(at!)}, not at $place.',
          Symbols.priority_high_rounded,
          Tone.warn,
        );
      }
      return RiderStatus(
        at == null
            ? '$who got off at $place'
            : '$who got off at ${fmt.time(at)}',
        at == null ? 'The driver has marked it.' : 'At $place.',
        Symbols.check_rounded,
        Tone.good,
      );
    }
    if (trip.boarded.contains(rider.id)) {
      final at = transport.gotOnAt(trip, rider.id);
      final from = morning
          ? transport.gotOnStop(trip, rider.id)?.name ?? place
          : 'school';
      return RiderStatus(
        at == null ? '$is_ on the bus' : '$who got on at ${fmt.time(at)}',
        at == null ? 'Got on at $from.' : 'At $from. Now on the bus.',
        Symbols.check_rounded,
        Tone.good,
      );
    }
    final boarding = transport.boardingStop(trip, rider);
    if (trip.left.contains(rider.id) && boarding != null) {
      final was = self ? 'You were' : '${rider.firstName} was';
      final at = transport.leftAt(trip, boarding);
      return RiderStatus(
        'The bus left without $them',
        '$was not at ${morning ? place : 'the bus'}'
            '${at == null ? '' : ' at ${fmt.time(at)}'}.',
        Symbols.priority_high_rounded,
        Tone.warn,
      );
    }
    if (transport.whyAway(trip, rider) case final reason?) {
      return RiderStatus(
        '$is_ not on this bus',
        '$reason.',
        Symbols.event_busy_rounded,
        Tone.plain,
      );
    }
    final gone =
        trip.state == TripState.finished ||
        (trip.state == TripState.running &&
            boarding != null &&
            transport.hasLeft(trip, boarding));
    if (gone) {
      final driven = transport.driverOf(transport.route(trip.routeId)) != null;
      return RiderStatus(
        'The driver has not marked $them as on the bus',
        self
            ? 'Tell the driver if you are on the bus.'
            : 'Call ${driven ? 'the driver or ' : ''}the school if you are '
                  'not sure.',
        Symbols.priority_high_rounded,
        Tone.warn,
      );
    }
    if (trip.state == TripState.running) {
      final here = transport.currentStop(trip);
      final there = trip.stopIndex == 0 || here.id == rider.stopId;
      return RiderStatus(
        '$is_ not on the bus yet',
        there && !trip.moving && (here.id == rider.stopId || !morning)
            ? 'The bus is at ${here.name} now.'
            : 'The bus has not reached $place.',
        Symbols.hourglass_empty_rounded,
        Tone.plain,
      );
    }
    final first = fmt.minute(
      transport.timeAt(trip, transport.currentStop(trip)),
    );
    return RiderStatus(
      '$who ${self ? 'get' : 'gets'} ${morning ? 'on' : 'off'} at $place',
      lateLeaving(transport, trip)
          ? 'This page changes as soon as the bus leaves.'
          : morning
          ? 'Be at the stop by ${fmt.minute(transport.timeAt(trip, stop!))}.'
          : self
          ? 'Be at the bus by $first.'
          : 'This page shows when ${rider.firstName} is on the bus.',
      Symbols.directions_bus_rounded,
      Tone.plain,
    );
  }
}

/// The rider's picture beside [RiderStatus], with a mark that says how it stands.
class RiderStatusRow extends StatelessWidget {
  const RiderStatusRow({
    super.key,
    required this.rider,
    required this.status,
    this.live = false,
  });

  final Student rider;
  final RiderStatus status;

  /// On the bus this minute.
  final bool live;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final (ground, ink) = switch (status.tone) {
      Tone.good => (p.isDark ? p.goodText : p.good, p.canvas),
      Tone.warn => (
        p.isDark ? p.warnText : p.warn,
        p.isDark ? p.canvas : p.ink,
      ),
      _ => (p.inkFaint, p.canvas),
    };
    return MergeSemantics(
      child: Row(
        children: [
          SizedBox.square(
            dimension: 60,
            child: Stack(
              children: [
                ExcludeSemantics(child: Avatar(rider, size: 56, live: live)),
                PositionedDirectional(
                  end: 0,
                  bottom: 0,
                  child: Swap(
                    value: status.icon,
                    child: Container(
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: ground,
                        border: Border.all(color: p.canvas, width: 2.5),
                      ),
                      child: Icon(
                        status.icon,
                        size: 15,
                        color: ink,
                        weight: 800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Swap(
              value: status.title,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(status.title, style: type.heading),
                  const SizedBox(height: 1),
                  Text(status.detail, style: type.small),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
