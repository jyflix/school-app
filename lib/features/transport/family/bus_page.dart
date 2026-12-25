import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/child_switch.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../map/bus_tracker.dart';
import '../shared/contact_row.dart';
import '../shared/plate.dart';
import '../shared/route_map.dart';
import '../shared/stop_line.dart';
import '../shared/words.dart';
import 'big_answer.dart';
import 'no_bus.dart';
import 'ride.dart';
import 'rider_status.dart';

/// The school bus as a family sees it: when it comes, where it is, and whether
/// their child is on it.
class BusPage extends StatefulWidget {
  const BusPage({super.key, this.routeId});

  /// The route a message was about.
  final String? routeId;

  @override
  State<BusPage> createState() => _BusPageState();
}

class _BusPageState extends State<BusPage> {
  /// Null once the reader has asked for their own bus instead.
  late String? _asked = widget.routeId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _showWhoItIsAbout());
  }

  /// A message about a route is about the child who rides it.
  void _showWhoItIsAbout() {
    if (!mounted || _asked == null) return;
    final session = context.read<SessionStore>();
    if (session.role != Role.parent) return;
    if (session.focusStudent.routeId == _asked) return;
    final rides = context
        .read<DirectoryStore>()
        .childrenOf(session.me.id)
        .where((c) => c.routeId == _asked)
        .firstOrNull;
    if (rides != null) session.pickChild(rides.id);
  }

  @override
  Widget build(BuildContext context) {
    watchAway(context);
    final session = context.watch<SessionStore>();
    final rider = session.focusStudent;
    final self = session.role == Role.student;
    final transport = context.watch<TransportStore>();

    if (_asked case final asked? when asked != rider.routeId) {
      return _notMine(context, transport, asked, rider, self: self);
    }
    final ride = Ride.of(context, rider);
    if (ride == null) return NoBusPage(rider: rider, self: self);

    final away =
        ride.stage != RideStage.nextDay &&
        transport.whyAway(ride.trip, rider) != null;

    return PageFrame(
      title: 'School bus',
      subtitle: ride.route.name,
      children: [
        const ChildSwitch(),
        // When the bus comes is not what matters about a child who is not on it.
        if (away)
          Padding(
            padding: const EdgeInsets.only(bottom: 22),
            child: _Status(ride: ride, self: self),
          )
        else
          const SizedBox.shrink(),
        BigAnswer(ride),
        const SizedBox(height: 18),
        BusTracker(
          trips: [ride.trip],
          builder: (context, buses) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RouteMap(
                route: ride.route,
                trip: ride.trip,
                motion: buses.first,
                homes: {ride.stop.id: rider},
              ),
              const SizedBox(height: 18),
              if (!away) _Status(ride: ride, self: self),
              if (!self) _Travelling(ride),
              Section(
                title: ride.morning ? 'The way to school' : 'The way home',
                child: StopLine(
                  trip: ride.trip,
                  stops: transport.stopsFor(ride.trip),
                  motion: buses.first,
                  mine: ride.stop.id,
                  row: (context, stop, i) => _StopRow(ride, stop, i),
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
              ContactRow(
                context.read<DirectoryStore>().find(ride.route.driverId)!,
                detail: 'Drives the ${ride.route.name}',
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Plate(ride.route.plate),
                  Text(
                    'Look for this number plate at the stop.',
                    style: context.type.small,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _notMine(
    BuildContext context,
    TransportStore transport,
    String asked,
    Student rider, {
    required bool self,
  }) {
    final route = transport.routes.where((r) => r.id == asked).firstOrNull;
    final who = self ? 'You are' : '${rider.firstName} is';
    return PageFrame(
      title: 'School bus',
      children: [
        const ChildSwitch(),
        EmptyState(
          title: route == null
              ? 'This route no longer runs'
              : '$who not on the ${route.name}',
          message: route == null
              ? 'The message was about a bus the school has taken off.'
              : 'It goes from ${route.stops.first.name} to '
                    '${route.stops.last.name}.',
          action: self ? 'Show my bus' : 'Show ${rider.firstName}’s bus',
          onAction: () => setState(() => _asked = null),
        ),
      ],
    );
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.ride, required this.self});

  final Ride ride;
  final bool self;

  @override
  Widget build(BuildContext context) {
    final transport = context.watch<TransportStore>();
    final Ride(:rider, :route) = ride;
    // Once the day is over, how it went matters more than tomorrow.
    final today = transport.trip(route.id, TripRun.afternoon);
    final trip =
        ride.stage == RideStage.nextDay && today.state == TripState.finished
        ? today
        : ride.trip;
    final earlier = transport.trip(route.id, TripRun.morning);
    final aboard =
        trip.state == TripState.running &&
        trip.boarded.contains(rider.id) &&
        !trip.dropped.contains(rider.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        RiderStatusRow(
          rider: rider,
          status: RiderStatus.of(context, trip, rider, self: self),
          live: aboard,
        ),
        if (trip.run == TripRun.afternoon && trip.state == TripState.waiting)
          if (earlier.dropped.contains(rider.id))
            _Earlier(whereabouts(context, earlier))
          else if (earlier.left.contains(rider.id))
            _Earlier(
              leftWithout(
                context,
                earlier,
                ride.stop,
                self ? 'you' : rider.firstName,
              ),
              missed: true,
            ),
      ],
    );
  }
}

/// How the morning run went, for a rider who was on it, or should have been.
class _Earlier extends StatelessWidget {
  const _Earlier(this.words, {this.missed = false});

  final String words;
  final bool missed;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Row(
      children: [
        SizedBox(
          width: 74,
          child: Center(
            child: Icon(
              missed ? Symbols.priority_high_rounded : Symbols.check_rounded,
              size: 22,
              weight: 700,
              color: missed ? p.warnText : p.goodText,
            ),
          ),
        ),
        Expanded(
          child: Text('$words this morning.', style: context.type.small),
        ),
      ],
    );
  }
}

/// Lets a parent say that their child is not taking this bus.
class _Travelling extends StatelessWidget {
  const _Travelling(this.ride);

  final Ride ride;

  @override
  Widget build(BuildContext context) {
    final Ride(:trip, :rider) = ride;
    final skipped = trip.skipped.contains(rider.id);
    // Nothing to decide once they are on it, or known to be somewhere else.
    if (trip.boarded.contains(rider.id) ||
        trip.dropped.contains(rider.id) ||
        ride.stage == RideStage.riding ||
        ride.stage == RideStage.atSchool ||
        ride.stage == RideStage.passed ||
        (!skipped && ride.transport.whyAway(trip, rider) != null)) {
      return const SizedBox.shrink();
    }
    final when = ride.stage == RideStage.nextDay
        ? context.fmt.dayInline(trip.date)
        : ride.morning
        ? 'this morning'
        : 'this afternoon';
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: SwitchRow(
        title: '${rider.firstName} takes the bus $when',
        subtitle: skipped
            ? 'The driver knows not to wait.'
            : 'Turn this off and the driver is told.',
        value: !skipped,
        onChanged: (on) => ride.transport.setTravelling(
          trip,
          rider.id,
          travelling: on,
          by: context.read<SessionStore>().me.id,
        ),
      ),
    );
  }
}

class _StopRow extends StatelessWidget {
  const _StopRow(this.ride, this.stop, this.index);

  final Ride ride;
  final BusStop stop;
  final int index;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final trip = ride.trip;
    final mine = stop.id == ride.stop.id;
    final next = ride.live && index == trip.stopIndex;
    final passed = ride.live && index < trip.stopIndex;
    final color = passed ? p.inkFaint : p.ink;
    final time = Text(
      context.fmt.minute(ride.transport.timeAt(trip, stop)),
      style: type.number.copyWith(
        fontSize: mine ? 18 : 16,
        color: color,
        fontWeight: mine ? FontWeight.w700 : null,
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  stop.name,
                  style: (mine ? type.heading : type.row).copyWith(
                    color: color,
                  ),
                ),
                if (next)
                  Text(
                    trip.moving ? 'Next stop' : 'The bus is here',
                    style: type.small.copyWith(color: p.inkSoft),
                  ),
                if (context.largeText) time,
              ],
            ),
          ),
          if (mine)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Avatar(ride.rider, size: 30),
            ),
          if (!context.largeText) time,
        ],
      ),
    );
  }
}
