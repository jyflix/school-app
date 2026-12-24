import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/contact.dart';
import '../../../app/people.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../map/buses_painter.dart' show paintSchool;
import '../map/map_ink.dart';
import '../shared/full_tag.dart';
import '../shared/words.dart';
import '../trip/rider_tiles.dart' show AllergyTag;
import 'rider_sheet.dart';

/// Everyone on the driver's route, hung along the road in the order the bus
/// reaches them.
class RidersPage extends StatefulWidget {
  const RidersPage({super.key});

  @override
  State<RidersPage> createState() => _RidersPageState();
}

class _RidersPageState extends State<RidersPage> {
  String _query = '';

  /// True while the page is first laid out. Only what is on the screen then
  /// makes an entrance; rows that scroll in later are simply there.
  bool _opening = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _opening = false);
  }

  bool _matches(DirectoryStore directory, BusStop? stop, Student rider) {
    final q = _query.trim().toLowerCase();
    return [
      rider.name,
      ?stop?.name,
      for (final g in directory.guardiansOf(rider.id)) g.name,
    ].any((words) => words.toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) {
    watchAway(context);
    final transport = context.watch<TransportStore>();
    final directory = context.watch<DirectoryStore>();
    final me = context.watch<SessionStore>().me;
    final route = transport.routeOfDriver(me.id);
    if (route == null) {
      return const PageFrame(
        title: 'Riders',
        children: [
          EmptyState(
            title: 'You have no route yet',
            message: 'Your riders show here once the office gives you one.',
          ),
        ],
      );
    }
    final trip = transport.tripAhead(route.id);
    final riders = transport.riders(route.id);
    final searching = _query.trim().isNotEmpty;
    final found = [
      for (final s in riders)
        if (_matches(directory, route.stop(s.stopId), s)) s,
    ];
    final away = [
      for (final s in riders)
        if (transport.whyAway(trip, s) != null) s,
    ].length;

    // The road, top to bottom.
    final rows = <Widget Function()>[];
    final stops = transport.stopsFor(trip);
    for (final (i, stop) in stops.indexed) {
      final here = [
        for (final s in riders)
          if (s.stopId == stop.id) s,
      ];
      final last = i == stops.length - 1;
      rows.add(
        () => _RoadRow(
          mark: stop.id == route.stops.last.id ? _Mark.school : _Mark.stop,
          above: i > 0,
          below: !last || here.isNotEmpty,
          child: _StopHeader(stop, trip, here.length),
        ),
      );
      for (final (n, s) in here.indexed) {
        rows.add(
          () => _RoadRow(
            below: !last || n < here.length - 1,
            child: _RiderTile(s, trip),
          ),
        );
      }
    }

    return PageFrame(
      title: 'Riders',
      subtitle:
          '${trip.run.title}'
          '${sameDay(trip.date, transport.now) ? '' : ' ${context.fmt.dayInline(trip.date)}'}, '
          '${Fmt.count(riders.length, 'rider')}'
          '${away == 0 ? '' : ', $away not travelling'}',
      pinned: SearchField(
        hint: 'Search by name, stop or parent',
        onChanged: (q) => setState(() => _query = q),
      ),
      slivers: [
        if (searching && found.isEmpty)
          SliverToBoxAdapter(
            child: EmptyState(
              title: 'Nobody called “${_query.trim()}”',
              message: 'Try a first name, a stop or a parent’s name.',
              compact: true,
            ),
          )
        else
          PageFrame.gutter(
            context,
            sliver: SliverList.builder(
              itemCount: searching ? found.length : rows.length,
              itemBuilder: (context, i) => searching
                  ? _RiderTile(
                      found[i],
                      trip,
                      stop: route.stop(found[i].stopId),
                    )
                  : _Entrance(
                      order: i ~/ 2,
                      play: () => _opening,
                      child: rows[i](),
                    ),
            ),
          ),
      ],
    );
  }
}

/// A [Reveal] for a row of a list that drops rows as they scroll away. Whether to
/// [play] is settled once, when the row is built.
class _Entrance extends StatefulWidget {
  const _Entrance({
    required this.order,
    required this.play,
    required this.child,
  });

  final int order;
  final ValueGetter<bool> play;
  final Widget child;

  @override
  State<_Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<_Entrance> {
  late final _plays = widget.play();

  @override
  Widget build(BuildContext context) =>
      _plays ? Reveal(order: widget.order, child: widget.child) : widget.child;
}

enum _Mark { none, stop, school }

/// One row with its bit of road on the left.
class _RoadRow extends StatelessWidget {
  const _RoadRow({
    required this.child,
    this.mark = _Mark.none,
    this.above = true,
    this.below = true,
  });

  final Widget child;
  final _Mark mark;

  /// Whether the road carries on past the top and the bottom of the row.
  final bool above;
  final bool below;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _RoadPainter(this, context.colors),
    child: Padding(
      padding: const EdgeInsetsDirectional.only(start: 42),
      child: child,
    ),
  );
}

class _RoadPainter extends CustomPainter {
  const _RoadPainter(this.row, this.p);

  final _RoadRow row;
  final Palette p;

  static const _x = 15.0;

  @override
  void paint(Canvas canvas, Size size) {
    // A header hangs its marker by its first line, not by its middle.
    final y = row.mark == _Mark.none ? size.height / 2 : size.height - 24;
    canvas.drawLine(
      Offset(_x, row.above ? -.5 : y),
      Offset(_x, row.below ? size.height + .5 : y),
      Paint()
        ..strokeWidth = 11
        ..strokeCap = row.above && row.below ? StrokeCap.butt : StrokeCap.round
        ..color = MapInk.of(p).road,
    );
    final at = Offset(_x, y);
    final paint = Paint();
    switch (row.mark) {
      case _Mark.none:
        break;
      case _Mark.school:
        paintSchool(canvas, p, at, 28);
      case _Mark.stop:
        canvas
          ..drawCircle(at, 11.5, paint..color = p.canvas)
          ..drawCircle(at, 9, paint..color = p.accent)
          ..drawCircle(at, 4.5, paint..color = p.canvas);
    }
  }

  @override
  bool shouldRepaint(_RoadPainter old) =>
      old.p != p ||
      old.row.mark != row.mark ||
      old.row.above != row.above ||
      old.row.below != row.below;
}

class _StopHeader extends StatelessWidget {
  const _StopHeader(this.stop, this.trip, this.riders);

  final BusStop stop;
  final Trip trip;
  final int riders;

  @override
  Widget build(BuildContext context) {
    final name = Semantics(
      header: true,
      child: Text(stop.name, style: context.type.title),
    );
    final time = Text(
      context.fmt.minute(context.read<TransportStore>().timeAt(trip, stop)),
      style: context.type.heading.copyWith(color: context.colors.inkSoft),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 10),
      child: context.largeText
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [time, name],
            )
          : Row(
              children: [
                Expanded(child: name),
                const SizedBox(width: 10),
                time,
              ],
            ),
    );
  }
}

class _RiderTile extends StatelessWidget {
  const _RiderTile(this.rider, this.trip, {this.stop});

  final Student rider;
  final Trip trip;

  /// Named on the row when it is not hanging under its stop.
  final BusStop? stop;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final parent = context
        .read<DirectoryStore>()
        .guardiansOf(rider.id)
        .firstOrNull;
    final away = context.read<TransportStore>().whyAway(trip, rider);
    final aboard =
        trip.boarded.contains(rider.id) && !trip.dropped.contains(rider.id);
    final grade = describe(context, rider);
    return Row(
      children: [
        Expanded(
          child: Pressable(
            onTap: () => showRider(context, rider, trip),
            dip: .985,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                children: [
                  // The name needs the room more than the picture does.
                  if (!context.largeText) ...[
                    AnimatedOpacity(
                      duration: context.motion(Motion.base),
                      opacity: away == null ? 1 : .4,
                      child: Avatar(rider, size: 48, live: aboard),
                    ),
                    const SizedBox(width: 14),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rider.name,
                          style: type.row.copyWith(
                            color: away == null ? null : p.inkFaint,
                          ),
                        ),
                        Text(
                          stop == null ? grade : '$grade, ${stop!.name}',
                          style: type.small,
                        ),
                        if (away == null && parent != null)
                          Text(
                            '${parent.name}, ${parent.relation.toLowerCase()}',
                            style: type.small.copyWith(color: p.inkFaint),
                          ),
                        if (away != null || rider.allergies.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                if (away != null)
                                  FullTag(
                                    away,
                                    icon: Symbols.event_busy_rounded,
                                  ),
                                if (rider.allergies.isNotEmpty)
                                  AllergyTag(rider),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (parent != null) ...[
          const SizedBox(width: 8),
          RoundButton(
            icon: Symbols.call_rounded,
            label: 'Call ${parent.name}',
            size: 48,
            fill: 1,
            color: p.isDark ? p.ink : p.accent,
            background: p.wash,
            onTap: () => callNumber(context, parent.phone),
          ),
        ],
      ],
    );
  }
}
