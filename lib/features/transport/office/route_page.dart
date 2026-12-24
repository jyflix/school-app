import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/nav.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../check/past_checks.dart';
import '../map/bus_tracker.dart';
import '../shared/contact_row.dart';
import '../shared/plate.dart';
import '../shared/route_map.dart';
import '../shared/seat_plan.dart';
import '../shared/stop_line.dart';
import '../shared/words.dart';
import 'alarm_banner.dart';
import 'stop_riders.dart';

/// One route as the office sees it.
class RoutePage extends StatelessWidget {
  const RoutePage(this.routeId, {super.key});

  final String routeId;

  @override
  Widget build(BuildContext context) {
    watchAway(context);
    final transport = context.watch<TransportStore>();
    final now = context.watch<SchoolClock>().now;
    final route = transport.routes.where((r) => r.id == routeId).firstOrNull;
    if (route == null) {
      return PageFrame(
        title: 'Bus routes',
        children: [
          EmptyState(
            title: 'This route no longer runs',
            message: 'It may have been taken off since the message was sent.',
            action: 'See all routes',
            onAction: () => context.open(Feature.transport),
          ),
        ],
      );
    }
    final trip =
        transport.runToShow(route.id) ??
        transport.trip(route.id, TripRun.morning, date: nextSchoolDay(now));
    final driver = context.read<DirectoryStore>().find(route.driverId)!;
    return PageFrame(
      title: route.name,
      children: [
        AlarmBanner(route),
        _DealtWith(transport.lastAlarm(route.id)),
        _Fault(transport.checkToday(route.id)),
        _Where(trip),
        const SizedBox(height: 16),
        BusTracker(
          trips: [trip],
          builder: (context, buses) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RouteMap(route: route, trip: trip, motion: buses.first),
              const SizedBox(height: 24),
              _Seats(route, trip),
              Section(
                title: trip.run.title,
                child: StopLine(
                  trip: trip,
                  stops: transport.stopsFor(trip),
                  motion: buses.first,
                  row: (context, stop, i) => _StopRow(trip, stop, i),
                ),
              ),
            ],
          ),
        ),
        Section(
          title: 'Driver',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ContactRow(driver, detail: driver.phone),
              const SizedBox(height: 10),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Plate(route.plate),
              ),
            ],
          ),
        ),
        _Checks(route),
      ],
    );
  }
}

/// Today's last call for help, once somebody has dealt with it.
class _DealtWith extends StatelessWidget {
  const _DealtWith(this.alarm);

  final BusAlarm? alarm;

  @override
  Widget build(BuildContext context) {
    final dealt = switch (alarm) {
      final a? when !a.isOpen => a,
      _ => null,
    };
    if (dealt == null) return const SizedBox.shrink();
    final who = context.read<DirectoryStore>().nameOf(dealt.dealtBy);
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Note(
        '$who dealt with a call for help at '
        '${context.fmt.time(dealt.dealtAt!)}. ${dealt.said.join(' ')}',
        icon: Symbols.support_agent_rounded,
        tone: Tone.plain,
      ),
    );
  }
}

/// Where the bus is, in the biggest type on the page.
class _Where extends StatelessWidget {
  const _Where(this.trip);

  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final words = whereabouts(context, trip);
    final late = delayWords(trip);
    final live = trip.state == TripState.running;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (live)
              const Padding(
                padding: EdgeInsetsDirectional.only(end: 8),
                child: LiveDot(size: 10),
              ),
            Expanded(
              child: Text(
                live
                    ? trip.run.title
                    : '${trip.run.title} ${context.fmt.dayInline(trip.date)}',
                style: type.heading.copyWith(color: context.colors.inkSoft),
              ),
            ),
          ],
        ),
        Swap(
          value: words,
          child: Text(words, style: type.display),
        ),
        Unfold(
          open: late != null,
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Note(
              '${late ?? ''}. Families on the route have been told.',
              icon: Symbols.schedule_rounded,
              tone: Tone.warn,
            ),
          ),
        ),
      ],
    );
  }
}

/// The seats: who is in them now, or how many are given out.
class _Seats extends StatelessWidget {
  const _Seats(this.route, this.trip);

  final BusRoute route;
  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final transport = context.watch<TransportStore>();
    final type = context.type;
    final p = context.colors;
    final live = trip.state == TripState.running;
    final riders = transport.riders(route.id).length;
    final count = live ? transport.onBoard(trip).length : riders;
    final free = route.capacity - riders;
    final seats = Text(
      free <= 0 ? 'Full' : '${Fmt.count(free, 'seat')} free',
      style: type.small,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            CountUp(count, style: type.figure),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                live ? 'on board, of $riders riders' : 'riders',
                style: type.heading,
              ),
            ),
            if (!context.largeText) seats,
          ],
        ),
        if (context.largeText) seats,
        const SizedBox(height: 12),
        Semantics(
          label: '$count of ${route.capacity} seats taken',
          child: SeatPlan(
            seats: route.capacity,
            taken: count,
            color: live ? p.sun : p.accent,
          ),
        ),
      ],
    );
  }
}

class _StopRow extends StatelessWidget {
  const _StopRow(this.trip, this.stop, this.index);

  final Trip trip;
  final BusStop stop;
  final int index;

  @override
  Widget build(BuildContext context) {
    final transport = context.watch<TransportStore>();
    final p = context.colors;
    final type = context.type;
    final riders = transport.riders(trip.routeId, stopId: stop.id);
    final live = trip.state == TripState.running;
    final passed = live && index < trip.stopIndex;
    final time = Text(
      context.fmt.minute(transport.timeAt(trip, stop)),
      style: type.number.copyWith(
        fontSize: 16,
        color: passed ? p.inkFaint : p.ink,
      ),
    );
    final name = Text(
      stop.name,
      style: type.row.copyWith(color: passed ? p.inkFaint : p.ink),
    );
    final large = context.largeText;
    // Nobody gets on at school in the morning, or off there in the afternoon.
    if (riders.isEmpty) {
      return large
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [name, time],
            )
          : Row(
              children: [
                Expanded(child: name),
                time,
              ],
            );
    }
    return Pressable(
      onTap: () => showStopRiders(context, trip, stop),
      dip: .985,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  name,
                  Text(_count(context, riders), style: type.small),
                  if (large) time,
                ],
              ),
            ),
            if (!large) ...[
              AvatarStack(riders, size: 28, max: 4),
              const SizedBox(width: 12),
              time,
            ],
          ],
        ),
      ),
    );
  }

  /// "4 riders", or how many of them have got on or off so far.
  String _count(BuildContext context, List<Student> riders) {
    final transport = context.read<TransportStore>();
    final away = [
      for (final s in riders)
        if (transport.whyAway(trip, s) != null) s,
    ].length;
    final marked = [
      for (final s in riders)
        if ((trip.run == TripRun.morning ? trip.boarded : trip.dropped)
            .contains(s.id))
          s,
    ].length;
    final done = marked == 0
        ? Fmt.count(riders.length, 'rider')
        : '$marked of ${riders.length} got '
              '${trip.run == TripRun.morning ? 'on' : 'off'}';
    return away == 0 ? done : '$done, $away away';
  }
}

/// A bus that failed its check today. The office is sent here by the alert, so it
/// comes before the map.
class _Fault extends StatelessWidget {
  const _Fault(this.check);

  final VehicleCheck? check;

  @override
  Widget build(BuildContext context) {
    final failed = switch (check) {
      final c? when !c.allClear => c,
      _ => null,
    };
    return Unfold(
      open: failed != null,
      child: failed == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Note(
                '${checkWords(failed)}. ${failed.note}',
                icon: Symbols.car_repair_rounded,
                tone: Tone.bad,
              ),
            ),
    );
  }
}

/// Today's check, and the ones before.
class _Checks extends StatelessWidget {
  const _Checks(this.route);

  final BusRoute route;

  @override
  Widget build(BuildContext context) {
    final transport = context.watch<TransportStore>();
    final today = transport.checkToday(route.id);
    final past = [
      for (final c in transport.checksFor(route.id))
        if (c != today) c,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Section(
          title: 'Bus check today',
          child: today == null
              ? const Note(
                  'Not done yet. The driver checks the bus before setting off.',
                  icon: Symbols.fact_check_rounded,
                  tone: Tone.plain,
                )
              : Facts([
                  (context.fmt.time(today.date), checkWords(today)),
                  if (today.note.isNotEmpty) ('Note', today.note),
                  ('Fuel', Fmt.percent(today.fuelPercent / 100)),
                  ('Odometer', grouped(today.odometer)),
                ]),
        ),
        PastChecks(past),
      ],
    );
  }
}
