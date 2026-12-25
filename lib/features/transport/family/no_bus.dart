import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/child_switch.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../map/bus_map.dart';
import '../map/bus_tracker.dart';
import '../shared/contact_row.dart';
import '../shared/route_colors.dart';

/// For a student who does not take the bus: says so, who to ask for a place, and
/// where the buses go.
class NoBusPage extends StatelessWidget {
  const NoBusPage({super.key, required this.rider, required this.self});

  final Student rider;
  final bool self;

  @override
  Widget build(BuildContext context) {
    final transport = context.watch<TransportStore>();
    final type = context.type;
    final p = context.colors;
    final desk = context.read<DirectoryStore>().firstWithRole(Role.frontDesk);
    // Parked at their first stops: this is about where they go, not about now.
    final trips = [
      for (final r in transport.routes)
        transport.trip(
          r.id,
          TripRun.morning,
          date: nextSchoolDay(context.fmt.now),
        ),
    ];
    return PageFrame(
      title: 'School bus',
      children: slideToChild(rider, [
        const ChildSwitch(),
        Text(
          self
              ? 'You do not take the bus'
              : '${rider.firstName} does not take the bus',
          style: type.display,
        ),
        const SizedBox(height: 6),
        Text(
          'The front desk gives out places on the buses. Ask them if you would '
          'like one.',
          style: type.body.copyWith(color: p.inkSoft),
        ),
        const SizedBox(height: 10),
        ContactRow(desk, detail: desk.title),
        Section(
          title: 'Where the buses go',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, box) => SizedBox(
                  height: math.min(math.max(box.maxWidth * .8, 260), 420),
                  child: BusTracker(
                    trips: trips,
                    builder: (context, buses) => BusMap(
                      buses: [
                        for (final (i, trip) in trips.indexed)
                          MapBus(
                            trip: trip,
                            motion: buses[i],
                            color: routeColor(context, transport, trip.routeId),
                          ),
                      ],
                      caption: false,
                      label: 'Map of the bus routes',
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Rows(
                children: [for (final r in transport.routes) _RouteStops(r)],
              ),
            ],
          ),
        ),
      ]),
    );
  }
}

class _RouteStops extends StatelessWidget {
  const _RouteStops(this.route);

  final BusRoute route;

  @override
  Widget build(BuildContext context) {
    final transport = context.watch<TransportStore>();
    final type = context.type;
    final free = route.capacity - transport.riders(route.id).length;
    final stops = route.stops.take(route.stops.length - 1).toList();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 14,
            height: 14,
            margin: const EdgeInsetsDirectional.only(top: 4, end: 12),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: routeColor(context, transport, route.id),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(route.name, style: type.row),
                const SizedBox(height: 2),
                Text(
                  '${Fmt.list([for (final s in stops) s.name])}. '
                  'Starts at ${context.fmt.minute(stops.first.morning)}.',
                  style: type.small,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Tag(free <= 0 ? 'Full' : '${Fmt.count(free, 'seat')} free'),
        ],
      ),
    );
  }
}
