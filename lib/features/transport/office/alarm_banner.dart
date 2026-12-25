import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/contact.dart';
import '../../../app/nav.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../shared/words.dart';

/// Every route's calls for help, for the top of a page that is not about buses.
class BusAlarms extends StatelessWidget {
  const BusAlarms({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final r in context.watch<TransportStore>().routes)
        AlarmBanner(
          r,
          padding: const EdgeInsets.only(top: 18),
          onOpen: () => context.open(Feature.transport, arg: r.id),
        ),
    ],
  );
}

/// A route's calls for help, above everything else until somebody in the office
/// has dealt with them. Shows nothing when there are none.
class AlarmBanner extends StatelessWidget {
  const AlarmBanner(
    this.route, {
    super.key,
    this.onOpen,
    this.padding = const EdgeInsets.only(bottom: 18),
  });

  final BusRoute route;

  /// Opens the route, on a page that shows them all.
  final VoidCallback? onOpen;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final alarms = watchBuses(context).openAlarms(route.id);
    final p = context.colors;
    final type = context.type;
    final fmt = context.fmt;
    final directory = context.read<DirectoryStore>();
    // Whoever called, also when someone else drives the route by now.
    final callers = {for (final a in alarms) a.driverId};
    String heading(BusAlarm a) => [
      sameDay(a.at, fmt.now) ? fmt.time(a.at) : fmt.dayTime(a.at),
      if (callers.length > 1) directory.nameOf(a.driverId),
    ].join(', ');
    return Unfold(
      open: alarms.isNotEmpty,
      child: alarms.isEmpty
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: padding,
              child: Panel(
                color: p.tint(p.bad),
                onTap: onOpen,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Symbols.emergency_home_rounded,
                          size: 30,
                          fill: 1,
                          color: p.badText,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Help needed on the ${route.name}',
                                style: type.title.copyWith(color: p.badText),
                              ),
                              for (final a in alarms)
                                for (final (i, words) in a.said.indexed) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    i > 0 ? words : '${heading(a)}. $words',
                                    style: type.body,
                                  ),
                                ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        for (final c in callers.map(directory.person))
                          AppButton(
                            'Call ${c.displayName}',
                            icon: Symbols.call_rounded,
                            onPressed: () => callNumber(context, c.phone),
                          ),
                        AppButton(
                          'Dealt with',
                          kind: ButtonKind.plain,
                          onPressed: () => _dealtWith(context, alarms),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  void _dealtWith(BuildContext context, List<BusAlarm> alarms) {
    final transport = context.read<TransportStore>();
    final me = context.read<SessionStore>().me.id;
    for (final a in alarms) {
      transport.dealWith(a.id, by: me);
    }
    Toast.show(
      context,
      'Marked as dealt with',
      icon: Symbols.check_rounded,
      action: 'Undo',
      onAction: () {
        for (final a in alarms) {
          transport.reopenAlarm(a.id);
        }
      },
    );
  }
}
