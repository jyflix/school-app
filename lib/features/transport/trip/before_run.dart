import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/nav.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../shared/words.dart';

/// Under the map before setting off: which run it is, when it leaves, and
/// anything to know first.
class BeforeRun extends StatelessWidget {
  const BeforeRun({super.key, required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context) {
    watchAway(context);
    final transport = context.watch<TransportStore>();
    final type = context.type;
    final p = context.colors;
    final fmt = context.fmt;
    final first = transport.stopsFor(trip).first;
    final riders = transport.riders(trip.routeId);
    final away = [
      for (final s in riders)
        if (whyAway(context, trip, s) != null) s,
    ];
    final wait = transport.minutesTo(trip, first.id);
    final morning = transport.trip(trip.routeId, TripRun.morning);
    final checked = transport.checkToday(trip.routeId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(trip.run.title, maxLines: 1, style: type.hero),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Leaves ${first.name} at ${fmt.minute(dueAt(trip, first))}'
          '${wait != null && wait > 0 ? ', in ${Fmt.minutes(wait)}' : ''}',
          style: type.heading,
        ),
        const SizedBox(height: 3),
        Text(
          '${Fmt.count(riders.length - away.length, 'rider')}, '
          '${Fmt.count(transport.route(trip.routeId).stops.length - 1, 'stop')}',
          style: type.body.copyWith(color: p.inkSoft),
        ),
        const SizedBox(height: 16),
        if (checked == null)
          const Note(
            'Walk round the bus before you set off.',
            icon: Symbols.fact_check_rounded,
            tone: Tone.warn,
          )
        else if (!checked.allClear)
          Note(
            'Today’s check found a problem. Make sure it is safe to drive.',
            icon: Symbols.warning_rounded,
            tone: Tone.warn,
            action: 'See the check',
            onAction: () => context.open(Feature.vehicleCheck),
          ),
        if (away.isNotEmpty) ...[
          const SizedBox(height: 18),
          Row(
            children: [
              AvatarStack([...away], size: 40, max: 4),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '${away.length <= 3 ? Fmt.list([for (final s in away) s.firstName]) : '${away.length} riders'} '
                  '${away.length == 1 ? 'is' : 'are'} not travelling',
                  style: type.body,
                ),
              ),
            ],
          ),
        ],
        if (trip.run == TripRun.afternoon &&
            morning.state == TripState.finished) ...[
          const SizedBox(height: 18),
          RowTile(
            leading: const IconMark(Symbols.done_all_rounded, quiet: true),
            title: 'Morning run finished',
            subtitle:
                '${morning.boarded.length} travelled. '
                '${whereabouts(context, morning)}.',
          ),
        ],
      ],
    );
  }
}
