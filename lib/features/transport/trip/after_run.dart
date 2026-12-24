import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../shared/words.dart';

/// Under the map at the end of a run: that it is over, who travelled, and who
/// did not.
class AfterRun extends StatelessWidget {
  const AfterRun({super.key, required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context) {
    watchAway(context);
    final transport = context.watch<TransportStore>();
    final type = context.type;
    final p = context.colors;
    final riders = transport.ridersOf(trip);
    final travelled = [
      for (final s in riders)
        if (trip.boarded.contains(s.id)) s,
    ];
    final stayed = [
      for (final s in riders)
        if (!trip.boarded.contains(s.id)) s,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${trip.run.title} finished',
          style: type.heading.copyWith(color: p.inkSoft),
        ),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            CountUp(
              travelled.length,
              style: type.figure.copyWith(fontSize: 64, height: 1),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('travelled today', style: type.title),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text('${whereabouts(context, trip)}.', style: type.body),
        const SizedBox(height: 16),
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: p.tint(p.good),
              ),
              child: DrawnTick(color: p.goodText, size: 24, width: 3.6),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text('Everyone is off the bus', style: type.heading),
            ),
          ],
        ),
        if (stayed.isNotEmpty)
          Section(
            title: 'Did not travel',
            child: Rows(
              indent: 58,
              children: [
                for (final s in stayed)
                  RowTile(
                    leading: Avatar(s),
                    title: s.name,
                    subtitle: [
                      ?transport.route(trip.routeId).stop(s.stopId)?.name,
                      ?transport.whyAway(trip, s)?.toLowerCase(),
                    ].join(', '),
                  ),
              ],
            ),
          ),
        if (trip.run == TripRun.afternoon) ...[
          const SizedBox(height: 24),
          Note(
            'Next run ${context.fmt.dayInline(nextSchoolDay(trip.date))} at '
            '${context.fmt.minute(transport.route(trip.routeId).stops.first.morning)}.',
            icon: Symbols.bedtime_rounded,
          ),
        ],
      ],
    );
  }
}
