import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/nav.dart';
import '../../../app/people.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../shared/full_tag.dart';
import '../shared/words.dart';

/// Who uses a stop, and how each of them stands on this run.
Future<void> showStopRiders(
  BuildContext context,
  Trip trip,
  BusStop stop,
) => showSheet<void>(
  context,
  title: stop.name,
  message:
      '${trip.run.title}, '
      '${context.fmt.minute(context.read<TransportStore>().timeAt(trip, stop))}',
  builder: (_) => _StopRiders(trip, stop),
);

class _StopRiders extends StatelessWidget {
  const _StopRiders(this.shown, this.stop);

  final Trip shown;
  final BusStop stop;

  @override
  Widget build(BuildContext context) {
    watchAway(context);
    final transport = context.watch<TransportStore>();
    final trip = transport.trip(shown.routeId, shown.run, date: shown.date);
    return Rows(
      indent: 58,
      children: [
        for (final s in transport.riders(trip.routeId, stopId: stop.id))
          PersonTile(
            s,
            trailing: _standing(transport, trip, s),
            onTap: () {
              final navigator = Navigator.of(context);
              final page = navigator.context;
              navigator.pop();
              page.open(Feature.studentProfile, arg: s.id);
            },
          ),
      ],
    );
  }

  Widget? _standing(TransportStore transport, Trip trip, Student rider) {
    if (transport.gotOffStop(trip, rider.id) case final off?) {
      if (trip.run == TripRun.afternoon && off.id != stop.id) {
        return FullTag(
          'Got off at ${off.name}',
          icon: Symbols.priority_high_rounded,
          tone: Tone.warn,
        );
      }
      return Tag(
        trip.run == TripRun.morning ? 'At school' : 'Got off',
        icon: Symbols.check_rounded,
        tone: Tone.good,
      );
    }
    if (trip.boarded.contains(rider.id)) {
      return const Tag('On the bus', tone: Tone.live);
    }
    return switch (transport.whyAway(trip, rider)) {
      final why? when trip.left.contains(rider.id) => FullTag(
        why,
        icon: Symbols.person_off_rounded,
        tone: Tone.warn,
      ),
      final why? => Tag(why),
      null => null,
    };
  }
}
