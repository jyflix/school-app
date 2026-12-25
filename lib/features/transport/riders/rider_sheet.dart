import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/people.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../shared/contact_row.dart';
import '../shared/words.dart';
import '../trip/correction.dart';

/// Everything a driver may need about one rider: what to look out for, who to
/// ring, whether they are travelling and, during a run, whether they are on the
/// bus.
Future<void> showRider(BuildContext context, Student rider, Trip trip) =>
    showSheet<void>(context, builder: (_) => _RiderSheet(rider, trip));

class _RiderSheet extends StatelessWidget {
  const _RiderSheet(this.rider, this.shown);

  final Student rider;
  final Trip shown;

  @override
  Widget build(BuildContext context) {
    watchAway(context);
    final transport = context.watch<TransportStore>();
    final trip = transport.trip(shown.routeId, shown.run, date: shown.date);
    final type = context.type;
    final stop = transport.route(trip.routeId).stop(rider.stopId);
    final boarding = transport.boardingStop(trip, rider);
    final onBus = trip.boarded.contains(rider.id);
    final left = trip.left.contains(rider.id);
    final skipped = trip.skipped.contains(rider.id);
    final reason = transport.whyAway(trip, rider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Avatar(rider, size: 68),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(rider.name, style: type.title),
                  Text(describe(context, rider), style: type.small),
                  if (onBus)
                    Text(
                      '${trip.dropped.contains(rider.id) ? 'Got off' : 'On the bus'}. '
                      '${rideWords(context, trip, rider)}',
                      style: type.small,
                    )
                  else if (stop != null)
                    Text(
                      '${stop.name}, ${context.fmt.minute(transport.timeAt(trip, stop))}',
                      style: type.small,
                    ),
                ],
              ),
            ),
          ],
        ),
        if (rider.allergies.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Note(
              'Allergic to ${Fmt.list([for (final a in rider.allergies) a.toLowerCase()])}.',
              icon: Symbols.medical_information_rounded,
              tone: Tone.warn,
            ),
          ),
        const SizedBox(height: 10),
        if (left && boarding != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Note(
              '${leftWithout(context, trip, boarding, rider.firstName)}.',
              icon: Symbols.person_off_rounded,
              tone: Tone.warn,
            ),
          )
        else if (reason != null && !skipped)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Note(
              '$reason, so do not wait for ${rider.firstName}.',
              icon: Symbols.event_busy_rounded,
              tone: Tone.plain,
            ),
          )
        // Once the bus has gone from their stop, it is no longer the question.
        else if (trip.state != TripState.finished &&
            !onBus &&
            boarding != null &&
            !transport.hasLeft(trip, boarding))
          SwitchRow(
            title: 'Travelling ${_when(context, trip)}',
            value: !skipped,
            onChanged: (on) => transport.setTravelling(
              trip,
              rider.id,
              travelling: on,
              by: context.read<SessionStore>().me.id,
            ),
          ),
        if (trip.state == TripState.running) ...[
          for (final c in Correction.of(transport, trip, rider))
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: AppButton(
                c.words,
                icon: c.icon,
                kind: ButtonKind.soft,
                wide: true,
                onPressed: () {
                  c.make(context, trip);
                  Navigator.pop(context);
                },
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Their family is told at once.', style: type.small),
          ),
        ],
        const SizedBox(height: 6),
        for (final g in context.read<DirectoryStore>().guardiansOf(rider.id))
          ContactRow(g, detail: g.relation),
      ],
    );
  }

  static String _when(BuildContext context, Trip trip) =>
      !sameDay(trip.date, context.fmt.now)
      ? context.fmt.dayInline(trip.date)
      : trip.run == TripRun.morning
      ? 'this morning'
      : 'this afternoon';
}
