import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/nav.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../check/past_checks.dart' show checkWords;
import '../map/bus_map.dart';
import '../map/bus_tracker.dart';
import '../shared/full_tag.dart';
import '../shared/route_colors.dart';
import '../shared/words.dart';
import 'alarm_banner.dart';
import 'route_strip.dart';

/// Every bus on one map, and how each run is going.
class RoutesPage extends StatelessWidget {
  const RoutesPage({super.key});

  @override
  Widget build(BuildContext context) {
    watchAway(context);
    // A bus has no driver once they leave the school.
    context.watch<DirectoryStore>();
    final transport = context.watch<TransportStore>();
    final now = context.watch<SchoolClock>().now;
    final trips = [
      for (final r in transport.routes)
        transport.runToShow(r.id) ??
            transport.trip(r.id, TripRun.morning, date: nextSchoolDay(now)),
    ];
    void open(String routeId) => context.open(Feature.transport, arg: routeId);
    return PageFrame(
      title: 'Bus routes',
      children: [
        for (final r in transport.routes)
          AlarmBanner(r, onOpen: () => open(r.id)),
        _Headline(trips),
        const SizedBox(height: 16),
        BusTracker(
          trips: trips,
          builder: (context, buses) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, box) => SizedBox(
                  height: math.min(math.max(box.maxWidth * .84, 270), 460),
                  child: BusMap(
                    buses: [
                      for (final (i, trip) in trips.indexed)
                        MapBus(
                          trip: trip,
                          motion: buses[i],
                          color: routeColor(context, transport, trip.routeId),
                        ),
                    ],
                    label: 'Map of all the buses',
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Rows(
                children: [
                  for (final (i, trip) in trips.indexed)
                    _RouteTile(
                      route: transport.routes[i],
                      trip: trip,
                      motion: buses[i],
                      onTap: () => open(trip.routeId),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One sentence for all the buses together.
class _Headline extends StatelessWidget {
  const _Headline(this.trips);

  final List<Trip> trips;

  @override
  Widget build(BuildContext context) {
    final transport = context.watch<TransportStore>();
    final fmt = context.fmt;
    final p = context.colors;
    final type = context.type;
    final live = [
      for (final t in trips)
        if (t.state == TripState.running) t,
    ];
    final aboard = [for (final t in live) ...transport.onBoard(t)].length;
    final waiting = [
      for (final t in trips)
        if (t.state == TripState.waiting) t,
    ];
    final (title, detail) = live.isNotEmpty
        ? (
            '${Fmt.count(live.length, 'bus', 'buses')} on the road',
            aboard == 0
                ? 'Nobody on board yet'
                : '${Fmt.count(aboard, 'child', 'children')} on board',
          )
        : waiting.isEmpty
        ? ('All the buses are back', 'Every run is finished for today.')
        : (
            _nextLeaves(context, transport, waiting),
            '${_runs(waiting)} ${fmt.dayInline(waiting.first.date)}. '
                '${Fmt.count(_expected(transport, waiting), 'rider')}'
                ' on ${Fmt.count(waiting.length, 'bus', 'buses')}.',
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Swap(
          value: title,
          child: Text(title, style: type.display),
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            if (live.isNotEmpty)
              const Padding(
                padding: EdgeInsetsDirectional.only(end: 8),
                child: LiveDot(size: 10),
              ),
            Expanded(
              child: Swap(
                value: detail,
                child: Text(
                  detail,
                  style: type.body.copyWith(color: p.inkSoft),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  static String _nextLeaves(
    BuildContext context,
    TransportStore transport,
    List<Trip> waiting,
  ) {
    final ahead = [
      for (final t in waiting)
        if (!lateLeaving(transport, t)) t,
    ];
    final first = [
      for (final t in ahead.isEmpty ? waiting : ahead)
        transport.timeAt(t, transport.stopsFor(t).first),
    ].reduce(math.min);
    return '${ahead.isEmpty ? 'Bus due out' : 'Next bus'} at '
        '${context.fmt.minute(first)}';
  }

  static String _runs(List<Trip> waiting) =>
      waiting.first.run == TripRun.morning ? 'Morning runs' : 'Afternoon runs';

  static int _expected(TransportStore transport, List<Trip> trips) =>
      [for (final t in trips) ...transport.expected(t)].length;
}

/// A route as a line on the departures board.
class _RouteTile extends StatelessWidget {
  const _RouteTile({
    required this.route,
    required this.trip,
    required this.motion,
    required this.onTap,
  });

  final BusRoute route;
  final Trip trip;
  final BusMotion motion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final transport = context.watch<TransportStore>();
    final p = context.colors;
    final type = context.type;
    final color = routeColor(context, transport, route.id);
    final driver = transport.driverOf(route);
    final live = trip.state == TripState.running;
    final riders = transport.riders(route.id).length;
    final seats = live
        ? '${transport.onBoard(trip).length} of $riders on board'
        : '$riders of ${route.capacity} seats taken';
    final tags = _tags(transport);
    return Pressable(
      onTap: onTap,
      dip: .985,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 14,
                  height: 14,
                  margin: const EdgeInsetsDirectional.only(end: 10),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                  ),
                ),
                Expanded(child: Text(route.name, style: type.title)),
                Icon(Symbols.chevron_right_rounded, color: p.inkFaint),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              [?driver?.displayName, route.plate].join(', '),
              style: type.small,
            ),
            const SizedBox(height: 8),
            RouteStrip(
              trip: trip,
              stops: route.stops.length,
              motion: motion,
              color: color,
            ),
            const SizedBox(height: 6),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              children: [
                Text(
                  whereabouts(context, trip),
                  style: type.small.copyWith(
                    color: p.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(seats, style: type.small),
              ],
            ),
            if (tags.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 9),
                child: Wrap(spacing: 6, runSpacing: 6, children: tags),
              ),
          ],
        ),
      ),
    );
  }

  /// What the office may have to do something about.
  List<Widget> _tags(TransportStore transport) {
    final check = transport.checkToday(route.id);
    final today = sameDay(trip.date, transport.now);
    return [
      if (transport.driverOf(route) == null)
        const FullTag(
          'No driver yet',
          icon: Symbols.person_off_rounded,
          tone: Tone.warn,
        ),
      if (delayWords(trip) case final late?)
        FullTag(late, icon: Symbols.schedule_rounded, tone: Tone.warn),
      if (check != null && !check.allClear)
        FullTag(
          checkWords(check),
          icon: Symbols.priority_high_rounded,
          tone: Tone.bad,
        )
      else if (check == null && today && trip.state != TripState.finished)
        const FullTag('Not checked today', icon: Symbols.fact_check_rounded),
    ];
  }
}
