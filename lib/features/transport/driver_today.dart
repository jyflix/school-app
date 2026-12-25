import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../app/today_frame.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'check/bus_side.dart';
import 'check/past_checks.dart';
import 'check/walk_round.dart' show blankMarks;
import 'map/bus_map.dart';
import 'map/bus_tracker.dart';
import 'riders/rider_sheet.dart';
import 'shared/words.dart';
import 'trip/big_action.dart';
import 'trip/start_run.dart';

/// A driver's day: the bus check first, then the next run.
class DriverToday extends StatelessWidget {
  const DriverToday({super.key});

  @override
  Widget build(BuildContext context) {
    final transport = watchBuses(context);
    final me = context.watch<SessionStore>().me;
    final route = transport.routeOfDriver(me.id);
    if (route == null) {
      return TodayFrame(
        momentAt: (minute) => bellMoment(context, minute),
        children: const [
          SizedBox(height: 22),
          EmptyState(
            title: 'You have no route yet',
            message: 'Your runs show here once the office gives you one.',
          ),
        ],
      );
    }
    final trip = transport.runToShow(route.id);
    final check = transport.checkToday(route.id);
    final morning = transport.trip(route.id, TripRun.morning);
    final away = [
      if (trip != null && trip.state != TripState.finished)
        for (final s in transport.riders(route.id))
          if (transport.whyAway(trip, s) != null) s,
    ];
    return TodayFrame(
      momentAt: (minute) => _momentAt(context, route, trip, minute),
      onTapMoment: (_) => context.open(Feature.trip),
      children: [
        if (trip != null) ...[
          if (check != null)
            _Checked(check)
          else if (trip.state == TripState.finished)
            const _NeverChecked()
          else
            const _CheckFirst(),
          if (trip.state != TripState.finished) _NextRun(route, trip),
        ],
        if (away.isNotEmpty)
          Section(
            title: 'Not travelling',
            action: 'All riders',
            onAction: () => context.open(Feature.riders),
            child: Rows(
              indent: 58,
              children: [
                for (final s in away)
                  RowTile(
                    leading: Opacity(opacity: .55, child: Avatar(s)),
                    title: s.name,
                    subtitle: [
                      ?route.stop(s.stopId)?.name,
                      transport.whyAway(trip!, s)!.toLowerCase(),
                    ].join(', '),
                    onTap: () => showRider(context, s, trip),
                  ),
              ],
            ),
          ),
        if (morning.state == TripState.finished)
          Section(
            title: 'Earlier today',
            child: Rows(
              indent: 58,
              children: [
                _Finished(morning),
                if (trip?.state == TripState.finished) _Finished(trip!),
              ],
            ),
          ),
      ],
    );
  }

  /// What the driver is doing at a minute of the day. For any minute but this
  /// one, it goes by the timetable.
  DayMoment _momentAt(
    BuildContext context,
    BusRoute route,
    Trip? trip,
    int minute,
  ) {
    final transport = context.read<TransportStore>();
    final fmt = context.fmt;
    final am = route.stops.first.morning;
    final pm = route.stops.last.afternoon;
    final tomorrow = nextSchoolDay(fmt.now);
    final next = 'Next run ${fmt.dayInline(tomorrow)} at ${fmt.minute(am)}';
    if (trip == null) {
      return DayMoment(
        eyebrow: 'Day off',
        title: 'No runs today',
        detail: next,
        live: false,
      );
    }
    final now = transport.clock.minuteOfDay;
    if (minute != now) {
      final run = minute < am ? (am, 'Morning run') : (pm, 'Afternoon run');
      return minute >= pm
          ? DayMoment(title: 'Afternoon run', detail: 'Taking everyone home')
          : DayMoment(
              eyebrow: minute < am ? 'Before the first run' : 'Between runs',
              title: run.$2,
              detail: 'Leaves at ${fmt.minute(run.$1)}',
              badge: 'in ${Fmt.minutes(run.$1 - minute)}',
              live: false,
            );
    }
    return switch (trip.state) {
      TripState.running => DayMoment(
        title: trip.run.title,
        detail: whereabouts(context, trip),
        badge: '${transport.onBoard(trip).length} on board',
      ),
      TripState.finished => DayMoment(
        eyebrow: 'Done for today',
        title: 'Both runs finished',
        detail: next,
        live: false,
      ),
      TripState.waiting => () {
        final first = transport.stopsFor(trip).first;
        final wait = transport.minutesTo(trip, first.id);
        final leaves = fmt.minute(transport.timeAt(trip, first));
        return DayMoment(
          eyebrow: trip.run == TripRun.morning ? 'First' : 'Between runs',
          title: trip.run.title,
          // The time is what matters, and with the stop beside it there would
          // be no room for it on a narrow phone. The run below has the stop.
          detail: lateLeaving(transport, trip)
              ? 'Was due to leave at $leaves'
              : 'Leaves at $leaves',
          badge: transport.neverRan(trip)
              ? null
              : wait == null || wait == 0
              ? 'Time to go'
              : 'in ${Fmt.minutes(wait)}',
          live: false,
        );
      }(),
    };
  }
}

/// Shown until the bus has been checked, above everything else.
class _CheckFirst extends StatelessWidget {
  const _CheckFirst();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22),
    child: Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Check the bus', style: context.type.title),
                    const SizedBox(height: 4),
                    Text(
                      'Eight things to look at before you set off.',
                      style: context.type.body.copyWith(
                        color: context.colors.inkSoft,
                      ),
                    ),
                  ],
                ),
              ),
              if (!context.largeText) ...[
                const SizedBox(width: 14),
                SizedBox.fromSize(
                  size: BusSide.size * .4,
                  child: BusSide(marks: blankMarks()),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          BigAction(
            'Start the check',
            icon: Symbols.fact_check_rounded,
            onTap: () => context.open(Feature.vehicleCheck),
          ),
        ],
      ),
    ),
  );
}

/// Once the runs are over it is too late to look before setting off.
class _NeverChecked extends StatelessWidget {
  const _NeverChecked();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(top: 14),
    child: RowTile(
      leading: IconMark(Symbols.fact_check_rounded, quiet: true),
      title: 'The bus was not checked today',
      subtitle: 'Look it over before the next run.',
    ),
  );
}

class _Checked extends StatelessWidget {
  const _Checked(this.check);

  final VehicleCheck check;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: RowTile(
        leading: IconMark(
          check.allClear
              ? Symbols.check_rounded
              : Symbols.priority_high_rounded,
          color: check.allClear ? p.goodText : p.badText,
          quiet: true,
        ),
        title: check.allClear ? 'Bus checked' : 'The check found a problem',
        subtitle: check.allClear
            ? 'All fine at ${context.fmt.time(check.date)}'
            : checkWords(check),
        onTap: () => context.open(Feature.vehicleCheck),
      ),
    );
  }
}

/// The run that is on, or comes next, with its map and the button to start it.
class _NextRun extends StatelessWidget {
  const _NextRun(this.route, this.trip);

  final BusRoute route;
  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final transport = context.watch<TransportStore>();
    final type = context.type;
    final p = context.colors;
    final live = trip.state == TripState.running;
    final first = transport.stopsFor(trip).first;
    final expected = transport.expected(trip).length;
    final checked = transport.checkToday(route.id) != null;
    return Section(
      title: live ? 'On the road' : 'Next run',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Pressable(
            onTap: () => context.open(Feature.trip),
            label: 'Open the ${trip.run.inline}. ${whereabouts(context, trip)}',
            excludeChildSemantics: true,
            dip: .985,
            radius: Corners.panel,
            child: SizedBox(
              height: 218,
              child: BusTracker(
                trips: [trip],
                builder: (context, buses) => BusMap(
                  buses: [MapBus(trip: trip, motion: buses.first)],
                  label: 'Map of ${route.name}',
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(trip.run.title, style: type.title),
          const SizedBox(height: 2),
          Text(
            live
                ? whereabouts(context, trip)
                : '${first.name} at ${context.fmt.minute(transport.timeAt(trip, first))}, '
                      '${Fmt.count(expected, 'rider')}',
            style: type.body.copyWith(color: p.inkSoft),
          ),
          const SizedBox(height: 14),
          BigAction(
            live ? 'Back to the run' : 'Start the ${trip.run.inline}',
            icon: Symbols.directions_bus_rounded,
            // The check is the thing to do until it is done.
            kind: checked || live ? ButtonKind.primary : ButtonKind.soft,
            onTap: () async {
              final started = live || await startRun(context, trip);
              if (started && context.mounted) context.open(Feature.trip);
            },
          ),
        ],
      ),
    );
  }
}

class _Finished extends StatelessWidget {
  const _Finished(this.trip);

  final Trip trip;

  @override
  Widget build(BuildContext context) => RowTile(
    leading: const IconMark(Symbols.done_all_rounded, quiet: true),
    title: '${trip.run.title} finished',
    subtitle:
        '${trip.boarded.length} travelled. ${whereabouts(context, trip)}.',
  );
}
