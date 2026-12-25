import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../riders/rider_sheet.dart';
import '../shared/words.dart';
import 'correction.dart';

/// Everybody on the route, by where they are now. A tick that was wrong can be
/// put right here, wherever the bus has got to by then.
Future<void> showRoster(BuildContext context, Trip trip) => showSheet<void>(
  context,
  title: 'Who is on the bus',
  message: 'Put right what is wrong. The family is told.',
  builder: (_) => _Roster(trip),
);

class _Roster extends StatelessWidget {
  const _Roster(this.shown);

  final Trip shown;

  @override
  Widget build(BuildContext context) {
    watchAway(context);
    final transport = context.watch<TransportStore>();
    final trip = transport.trip(shown.routeId, shown.run, date: shown.date);
    final groups = {
      'On the bus': <Student>[],
      'Got off': <Student>[],
      'Not on the bus': <Student>[],
    };
    for (final s in transport.ridersOf(trip)) {
      final group = trip.dropped.contains(s.id)
          ? 'Got off'
          : trip.boarded.contains(s.id)
          ? 'On the bus'
          : 'Not on the bus';
      groups[group]!.add(s);
    }
    groups.removeWhere((_, riders) => riders.isEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final MapEntry(key: title, value: riders) in groups.entries)
          Section(
            title: '$title, ${riders.length}',
            top: title == groups.keys.first ? 0 : 22,
            child: Rows(
              indent: 58,
              children: [
                for (final s in riders) _Rider(s, trip, key: ValueKey(s.id)),
              ],
            ),
          ),
      ],
    );
  }
}

class _Rider extends StatelessWidget {
  const _Rider(this.rider, this.trip, {super.key});

  final Student rider;
  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final likely = Correction.of(
      context.read<TransportStore>(),
      trip,
      rider,
    ).first;
    final row = RowTile(
      leading: Avatar(rider),
      title: rider.name,
      subtitle: rideWords(context, trip, rider),
      trailing: const SizedBox.shrink(),
      onTap: () => showRider(context, rider, trip),
    );
    final button = AppButton(
      likely.short,
      small: true,
      kind: ButtonKind.soft,
      onPressed: () => likely.make(context, trip),
    );
    if (context.largeText) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          row,
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 58, bottom: 12),
            child: button,
          ),
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: row),
        button,
      ],
    );
  }
}
