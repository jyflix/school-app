import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../map/bus_map.dart';
import '../shared/full_tag.dart';
import '../shared/words.dart';
import 'late_sheet.dart';
import 'rider_tiles.dart';
import 'seat_check.dart';
import 'stop_work.dart';

/// Under the map during a run: the stop, in the largest type on the page, and
/// who gets on or off there.
class OnTheRoad extends StatelessWidget {
  const OnTheRoad({
    super.key,
    required this.trip,
    required this.map,
    required this.seatsChecked,
    required this.onSeatsChecked,
  });

  final Trip trip;
  final BusMapHandle map;
  final bool seatsChecked;
  final VoidCallback onSeatsChecked;

  /// Ticks a rider, and sends their picture hopping onto the bus or off it.
  void _tick(BuildContext context, Student rider, {int place = 0}) {
    final transport = context.read<TransportStore>();
    final now = transport.trip(trip.routeId, trip.run);
    final work = StopWork.of(context, now);
    final hops = !work.done(rider);
    final picture = rectOf(PictureKey(rider.id));
    final bus = map.busRect;
    work.boarding
        ? transport.tickOn(now, rider.id)
        : transport.tickOff(now, rider.id);
    if (!hops) return;
    if (bus == null || picture == null) return _showNext(context);
    _hop(
      context,
      rider,
      from: work.boarding ? picture : bus,
      to: work.boarding ? bus : picture,
      place: place,
    );
  }

  /// A child whose own stop is another one gets on or off here.
  Future<void> _someoneElse(BuildContext context, StopWork work) async {
    final rider = await pickOne<Student>(
      context,
      title: 'Who got ${work.boarding ? 'on' : 'off'} at ${work.stop.name}?',
      options: work.others,
      label: (s) => s.name,
      detail: (s) => rideWords(context, work.trip, s),
      leading: Avatar.new,
    );
    if (rider != null && context.mounted) _tick(context, rider);
  }

  /// The hop itself. It always runs from the page's own context, which outlives
  /// the button that was pressed.
  Future<void> _hop(
    BuildContext context,
    Student rider, {
    required Rect from,
    required Rect to,
    required int place,
  }) async {
    await flyTo(
      context,
      from: from,
      to: to,
      lift: 96,
      // One behind the other when several go at once.
      duration: Duration(milliseconds: 620 + place * 90),
      child: Avatar(rider, size: 56),
    );
    if (!context.mounted) return;
    Haptic.tick(context);
    map.bob();
    _showNext(context);
  }

  /// Brings whoever is next into view, so a list longer than the screen can be
  /// ticked from top to bottom without scrolling.
  void _showNext(BuildContext context) {
    final now = context.read<TransportStore>().trip(trip.routeId, trip.run);
    final next = StopWork.of(context, now).missing.firstOrNull;
    if (next == null || now.moving) return;
    final picture = PictureKey(next.id).currentContext?.findRenderObject();
    picture?.showOnScreen(
      rect: picture.paintBounds.inflate(24),
      duration: context.motion(Motion.slow),
      curve: Motion.enter,
    );
  }

  @override
  Widget build(BuildContext context) {
    final transport = watchBuses(context);
    final type = context.type;
    final p = context.colors;
    final work = StopWork.of(context, trip);
    final minutes = transport.minutesTo(trip, work.stop.id);
    final last = transport.isLastStop(trip);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (trip.moving) ...[const LiveDot(), const SizedBox(width: 8)],
            Text(
              trip.moving ? 'Next stop' : 'Now at',
              style: type.heading.copyWith(color: p.inkSoft),
            ),
            const Spacer(),
            if (trip.moving && minutes != null)
              Odometer(
                Fmt.minutes(minutes),
                style: type.heading.copyWith(color: p.ink),
              ),
          ],
        ),
        const SizedBox(height: 2),
        Semantics(
          headingLevel: 1,
          child: Swap(
            value: work.stop.id,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(work.stop.name, maxLines: 1, style: type.hero),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [
            _Due(trip, transport.timeAt(trip, work.stop)),
            AppButton(
              trip.delayMinutes > 0 ? 'Change' : 'Report a delay',
              icon: Symbols.schedule_rounded,
              kind: ButtonKind.soft,
              onPressed: () => reportLate(context, trip),
            ),
          ],
        ),
        const SizedBox(height: 18),
        if (trip.moving)
          _WhoIsNext(work)
        else ...[
          if (work.riders.isNotEmpty) ...[
            _Tally(
              work,
              onAll: () {
                for (final (i, s) in work.missing.indexed) {
                  _tick(context, s, place: i);
                }
              },
            ),
            const SizedBox(height: 6),
            RidersHere(work: work, onTick: (s) => _tick(context, s)),
          ] else if (!last)
            Text('Nobody gets off here today.', style: type.body),
          if (work.others.isNotEmpty)
            RowTile(
              leading: IconMark(
                work.boarding
                    ? Symbols.person_add_rounded
                    : Symbols.directions_walk_rounded,
                size: 56,
                quiet: true,
              ),
              title: 'Someone else got ${work.boarding ? 'on' : 'off'} here',
              trailing: const SizedBox.shrink(),
              onTap: () => _someoneElse(context, work),
            ),
          if (last) ...[
            const SizedBox(height: 14),
            SeatCheck(
              seats: transport.route(trip.routeId).capacity,
              // In the morning everyone walks off at school together.
              stillOn: trip.run == TripRun.morning
                  ? const []
                  : transport.onBoard(trip),
              checked: seatsChecked,
              onCheck: onSeatsChecked,
            ),
          ],
        ],
      ],
    );
  }
}

class _Due extends StatelessWidget {
  const _Due(this.trip, this.minute);

  final Trip trip;

  /// When the bus gets here, or got here.
  final int minute;

  @override
  Widget build(BuildContext context) {
    final late = delayWords(trip);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${trip.moving ? 'Due' : 'Here since'} ${context.fmt.minute(minute)}',
          style: context.type.heading,
        ),
        if (late != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: FullTag(
              late,
              icon: Symbols.schedule_rounded,
              tone: Tone.warn,
            ),
          ),
      ],
    );
  }
}

/// While driving there is nothing to tick, so this only says who to look for.
class _WhoIsNext extends StatelessWidget {
  const _WhoIsNext(this.work);

  final StopWork work;

  @override
  Widget build(BuildContext context) {
    final waiting = work.missing;
    final school = !work.boarding && work.trip.run == TripRun.morning;
    final n = waiting.length;
    return Row(
      children: [
        if (waiting.isNotEmpty) ...[
          AvatarStack([...waiting], size: 46, max: 5),
          const SizedBox(width: 14),
        ],
        Expanded(
          child: Text(
            school
                ? 'Everyone gets off here'
                : n == 0
                ? 'Nobody to stop for'
                : work.boarding
                ? '$n to pick up'
                : '$n to drop off',
            style: context.type.heading,
          ),
        ),
      ],
    );
  }
}

/// How many of the riders here have been ticked.
class _Tally extends StatelessWidget {
  const _Tally(this.work, {required this.onAll});

  final StopWork work;

  /// Ticks a whole busload at once.
  final VoidCallback onAll;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final expected = work.expected;
    final done = work.doneCount;
    final all = done >= expected.length;
    final none = expected.isEmpty && done == 0;
    final words = work.boarding
        ? (none
              ? 'Nobody gets on here today'
              : all
              ? 'Everyone is on'
              : '$done of ${expected.length} on the bus')
        : (all ? 'Everyone is off' : '$done of ${expected.length} got off');
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        runSpacing: 8,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (all && !none) ...[
                DrawnTick(color: p.goodText, size: 24),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Swap(
                  value: words,
                  child: Text(words, style: context.type.heading),
                ),
              ),
            ],
          ),
          if (work.riders.length > 8 && !all)
            AppButton(
              'Everyone is on',
              small: true,
              kind: ButtonKind.soft,
              icon: Symbols.done_all_rounded,
              onPressed: onAll,
            ),
        ],
      ),
    );
  }
}
