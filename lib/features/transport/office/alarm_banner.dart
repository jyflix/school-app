import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/contact.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../shared/words.dart';

/// Today's calls for help from a route, above everything else until somebody in
/// the office has dealt with them. Shows nothing when there are none.
class AlarmBanner extends StatelessWidget {
  const AlarmBanner(this.route, {super.key, this.onOpen});

  final BusRoute route;

  /// Opens the route, on a page that shows them all.
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final inbox = context.watch<InboxStore>();
    final me = context.select((SessionStore s) => s.me);
    final alarms = alarmsFrom(inbox, route.id, me);
    final p = context.colors;
    final type = context.type;
    final driver = context.read<DirectoryStore>().find(route.driverId)!;
    return Unfold(
      open: alarms.isNotEmpty,
      child: alarms.isEmpty
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(bottom: 18),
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
                              for (final a in alarms) ...[
                                const SizedBox(height: 4),
                                Text(
                                  '${context.fmt.time(a.at)}. '
                                  '${_words(a, driver)}',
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
                        AppButton(
                          'Call ${driver.displayName}',
                          icon: Symbols.call_rounded,
                          onPressed: () => callNumber(context, driver.phone),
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

  /// Without the name at the front: the button below has it.
  static String _words(AppAlert alarm, Person driver) =>
      alarm.body.replaceFirst('${driver.displayName}: ', '');

  void _dealtWith(BuildContext context, List<AppAlert> alarms) {
    final inbox = context.read<InboxStore>();
    for (final a in alarms) {
      inbox.dismiss(a.id);
    }
    Toast.show(
      context,
      'Marked as dealt with',
      icon: Symbols.check_rounded,
      action: 'Undo',
      onAction: () {
        for (final a in alarms.reversed) {
          inbox.undoDismiss(a);
        }
      },
    );
  }
}
