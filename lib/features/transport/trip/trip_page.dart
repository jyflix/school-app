import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/nav.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../map/bus_map.dart';
import '../map/bus_tracker.dart';
import '../map/map_names.dart';
import '../shared/words.dart';
import 'after_run.dart';
import 'alarm.dart';
import 'before_run.dart';
import 'big_action.dart';
import 'leave_sheet.dart';
import 'on_the_road.dart';
import 'roster.dart';
import 'start_run.dart';
import 'stop_work.dart';

/// The driver's page: one map, one stop at a time, and one big thing to do next.
class TripPage extends StatefulWidget {
  const TripPage({super.key});

  @override
  State<TripPage> createState() => _TripPageState();
}

class _TripPageState extends State<TripPage> {
  final _map = BusMapHandle();

  /// The trip that has just ended, kept on screen until the driver has seen who
  /// travelled.
  String? _ended;

  /// The trip whose seats have been checked.
  String? _checkedSeats;

  /// The most of the page the map ever takes.
  static const _mapShare = .54;

  Trip _fresh(Trip trip) =>
      context.read<TransportStore>().trip(trip.routeId, trip.run);

  // Actions -------------------------------------------------------------------

  Future<void> _leave(Trip trip) async {
    final transport = context.read<TransportStore>();
    final work = StopWork.of(context, trip);
    final missing = work.missing;
    if (missing.isNotEmpty) {
      final choice = await askAboutMissing(
        context,
        missing: missing,
        stop: work.stop,
        boarding: work.boarding,
      );
      if (choice == null || !mounted) return;
      switch (choice) {
        case LeaveChoice.tick:
          for (final s in missing) {
            work.boarding
                ? transport.tickOn(_fresh(trip), s.id)
                : transport.tickOff(_fresh(trip), s.id);
          }
        case LeaveChoice.neverOn:
          for (final s in missing) {
            transport.toggleBoarded(_fresh(trip), s.id);
          }
        case LeaveChoice.goAnyway when work.boarding:
          transport.leaveWithout(_fresh(trip), [for (final s in missing) s.id]);
        case LeaveChoice.goAnyway:
          break;
      }
    }
    transport.depart(_fresh(trip));
    Haptic.tap(context);
  }

  void _finish(Trip trip) {
    context.read<TransportStore>().finish(_fresh(trip));
    setState(() => _ended = trip.id);
  }

  // Layout --------------------------------------------------------------------

  Widget? _action(BuildContext context, Trip trip) {
    final transport = context.read<TransportStore>();
    final stop = transport.currentStop(trip).name;
    switch (trip.state) {
      case TripState.finished:
        return trip.run == TripRun.afternoon
            ? null
            : BigAction('Done', onTap: () => setState(() => _ended = null));
      case TripState.waiting:
        final start = 'Start the ${trip.run.inline}';
        if (transport.checkToday(trip.routeId) != null) {
          return BigAction(start, onTap: () => startRun(context, trip));
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BigAction(
              'Check the bus',
              icon: Symbols.fact_check_rounded,
              onTap: () => context.open(Feature.vehicleCheck),
            ),
            AppButton(
              'Start without checking',
              kind: ButtonKind.plain,
              onPressed: () => startRun(context, trip, uncheckedIsFine: true),
            ),
          ],
        );
      case TripState.running when trip.moving:
        return BigAction(
          'Arrived at $stop',
          icon: Symbols.pin_drop_rounded,
          onTap: () {
            transport.arrive(_fresh(trip));
            Haptic.success(context);
          },
        );
      case TripState.running when transport.isLastStop(trip):
        final empty =
            trip.run == TripRun.morning || transport.onBoard(trip).isEmpty;
        return SlideAction(
          'Finish the run',
          key: ValueKey(trip.id),
          onDone: empty && _checkedSeats == trip.id
              ? () => _finish(trip)
              : null,
        );
      case TripState.running:
        return BigAction(
          'Leave $stop',
          icon: Symbols.arrow_forward_rounded,
          onTap: () => _leave(trip),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    watchAway(context);
    final transport = context.watch<TransportStore>();
    final me = context.watch<SessionStore>().me;
    final route = transport.routeOfDriver(me.id);
    if (route == null) return const _NoRoute();
    final next = transport.runToShow(route.id);
    final morning = transport.trip(route.id, TripRun.morning);
    // Only while nothing else has begun: the next run, or another day.
    final trip = morning.id == _ended && next?.state == TripState.waiting
        ? morning
        : next;
    if (trip == null) return _NoRunToday(route);

    final p = context.colors;
    final media = MediaQuery.of(context);
    final side = PageFrame.margin(context);
    final action = _action(context, trip);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayFor(p.brightness),
      child: Scaffold(
        backgroundColor: p.canvas,
        body: BusTracker(
          trips: [trip],
          builder: (context, buses) => LayoutBuilder(
            builder: (context, box) {
              // The map is what matters on the road. At a stop it is the children.
              final share = switch (trip.state) {
                TripState.running => trip.moving ? _mapShare : .3,
                _ => .43,
              };
              return Column(
                children: [
                  Expanded(
                    child: CustomScrollView(
                      slivers: [
                        TweenAnimationBuilder(
                          tween: Tween(end: share),
                          duration: context.motion(Motion.scene),
                          curve: Motion.move,
                          builder: (context, share, _) =>
                              SliverPersistentHeader(
                                pinned: true,
                                delegate: _MapDelegate(
                                  trip: trip,
                                  motion: buses.first,
                                  map: _map,
                                  inset: media.padding.top,
                                  height: box.maxHeight * share,
                                  room: box.maxHeight * _mapShare,
                                ),
                              ),
                        ),
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(side, 6, side, 28),
                          sliver: SliverToBoxAdapter(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Simulated(),
                                const SizedBox(height: 12),
                                _Phase(
                                  id: '${trip.id}/${trip.state.name}',
                                  child: switch (trip.state) {
                                    TripState.waiting => BeforeRun(trip: trip),
                                    TripState.finished => AfterRun(trip: trip),
                                    TripState.running => OnTheRoad(
                                      trip: trip,
                                      map: _map,
                                      seatsChecked: _checkedSeats == trip.id,
                                      onSeatsChecked: () => setState(
                                        () => _checkedSeats = trip.id,
                                      ),
                                    ),
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (action != null)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: p.canvas,
                        border: Border(top: BorderSide(color: p.line)),
                      ),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          side,
                          12,
                          side,
                          12 + media.padding.bottom,
                        ),
                        child: SizedBox(width: double.infinity, child: action),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Fades from one part of the run to the next.
class _Phase extends StatelessWidget {
  const _Phase({required this.id, required this.child});

  final String id;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: context.motion(Motion.slow),
    switchInCurve: const Interval(.4, 1, curve: Motion.enter),
    switchOutCurve: const Interval(.6, 1),
    layoutBuilder: (current, previous) => Stack(
      alignment: Alignment.topCenter,
      children: [...previous, ?current],
    ),
    child: KeyedSubtree(key: ValueKey(id), child: child),
  );
}

/// The map. It folds up at a stop and as the page scrolls. The picture behind
/// keeps its size, so the bus stays in the middle and nothing is laid out again.
class _MapDelegate extends SliverPersistentHeaderDelegate {
  const _MapDelegate({
    required this.trip,
    required this.motion,
    required this.map,
    required this.inset,
    required this.height,
    required this.room,
  });

  final Trip trip;
  final BusMotion motion;
  final BusMapHandle map;

  /// The status bar.
  final double inset;
  final double height;

  /// The height of the picture behind, however much of it shows.
  final double room;

  /// What the buttons on the map take up at the top.
  static const _buttons = 76.0;

  @override
  double get maxExtent => math.max(
    height,
    // On a small phone there is still room for the bus under the buttons.
    trip.state == TripState.running ? inset + _buttons + 64 : minExtent,
  );

  @override
  double get minExtent => inset + 96;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) {
    final p = context.colors;
    final transport = context.read<TransportStore>();
    final live = trip.state == TripState.running;
    final side = PageFrame.margin(context);
    final picture = math.max(room, maxExtent);
    final cut = (picture - maxExtent) / 2;
    return Stack(
      fit: StackFit.expand,
      children: [
        ClipRect(
          child: OverflowBox(
            minHeight: picture,
            maxHeight: picture,
            child: BusMap(
              handle: map,
              radius: 0,
              follow: live,
              caption: false,
              insets: EdgeInsets.only(
                top: cut + inset + (live ? _buttons : 0),
                bottom: cut,
              ),
              buses: [MapBus(trip: trip, motion: motion)],
              label:
                  'Map of ${transport.route(trip.routeId).name}. '
                  '${whereabouts(context, trip)}.',
            ),
          ),
        ),
        Positioned(
          left: side - 6,
          right: side - 6,
          top: inset + 8,
          child: Row(
            children: [
              if (ModalRoute.canPopOf(context) ?? false)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: RoundButton(
                    icon: Symbols.arrow_back_rounded,
                    label: 'Back',
                    background: p.raised,
                    onTap: () => Navigator.maybePop(context),
                  ),
                ),
              if (live) ...[
                _Aboard(trip),
                const SizedBox(width: 8),
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: AlarmButton(trip: trip),
                  ),
                ),
              ],
            ],
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Container(height: 1, color: p.line),
        ),
      ],
    );
  }

  @override
  bool shouldRebuild(_MapDelegate old) => true;
}

/// How many children are on the bus. Opens who they are.
class _Aboard extends StatelessWidget {
  const _Aboard(this.trip);

  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final count = context.read<TransportStore>().onBoard(trip).length;
    return Pressable(
      onTap: () => showRoster(context, trip),
      label:
          '${Fmt.count(count, 'child', 'children')} on the bus. '
          'See who',
      excludeChildSemantics: true,
      radius: 40,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 10, 8),
        decoration: BoxDecoration(
          color: p.raised,
          borderRadius: BorderRadius.circular(40),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Symbols.directions_bus_rounded,
              size: 26,
              fill: 1,
              color: p.ink,
            ),
            const SizedBox(width: 8),
            Odometer('$count', style: context.type.title),
            const SizedBox(width: 2),
            Icon(
              Symbols.keyboard_arrow_down_rounded,
              size: 24,
              color: p.inkSoft,
            ),
          ],
        ),
      ),
    );
  }
}

class _NoRunToday extends StatelessWidget {
  const _NoRunToday(this.route);

  final BusRoute route;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final next = nextSchoolDay(fmt.now);
    return PageFrame(
      title: 'Trip',
      children: [
        EmptyState(
          title: 'No runs today',
          message:
              'The next one leaves ${route.stops.first.name} on '
              '${fmt.weekday(next)} at '
              '${fmt.minute(route.stops.first.morning)}.',
          action: 'See your riders',
          onAction: () => context.open(Feature.riders),
        ),
      ],
    );
  }
}

class _NoRoute extends StatelessWidget {
  const _NoRoute();

  @override
  Widget build(BuildContext context) => PageFrame(
    title: 'Trip',
    children: [
      EmptyState(
        title: 'You have no route yet',
        message: 'Your runs show here once the office gives you one.',
        action: 'Message the office',
        onAction: () {
          final chat = context.read<ChatStore>();
          final office = context.read<DirectoryStore>().firstWithRole(
            Role.frontDesk,
          );
          final me = context.read<SessionStore>().me.id;
          context.open(Feature.chat, arg: chat.openWith(me, office.id).id);
        },
      ),
    ],
  );
}
