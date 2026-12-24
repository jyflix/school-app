import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../map/bus_map.dart';
import '../map/bus_tracker.dart';
import 'words.dart';

/// One route's map as it sits on a page. While the bus is on the road a button
/// goes from the whole route to the bus and back.
class RouteMap extends StatefulWidget {
  const RouteMap({
    super.key,
    required this.route,
    required this.trip,
    required this.motion,
    this.homes = const {},
  });

  final BusRoute route;
  final Trip trip;
  final BusMotion motion;

  /// See [BusMap.homes].
  final Map<String, Person> homes;

  @override
  State<RouteMap> createState() => _RouteMapState();
}

class _RouteMapState extends State<RouteMap> {
  bool _close = false;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final live = widget.trip.state == TripState.running;
    final close = _close && live;
    return LayoutBuilder(
      builder: (context, box) => SizedBox(
        height: math.min(math.max(box.maxWidth * .86, 270), 420),
        child: Stack(
          children: [
            Positioned.fill(
              child: BusMap(
                buses: [MapBus(trip: widget.trip, motion: widget.motion)],
                follow: close,
                homes: widget.homes,
                corner: const Size(62, 62),
                label:
                    'Map of the ${widget.route.name}. '
                    '${whereabouts(context, widget.trip)}.',
              ),
            ),
            if (live)
              Positioned(
                right: 10,
                top: 10,
                child: RoundButton(
                  icon: close
                      ? Symbols.zoom_out_map_rounded
                      : Symbols.my_location_rounded,
                  label: close ? 'Show the whole route' : 'Follow the bus',
                  color: p.ink,
                  background: p.canvas,
                  onTap: () => setState(() => _close = !close),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
