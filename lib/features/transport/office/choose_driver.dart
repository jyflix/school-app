import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/nav.dart';
import '../../../app/people.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';

/// Lets the principal give a route to a driver who has none of their own. Shows
/// nothing to anyone else, or while there is nothing to choose.
class ChooseDriver extends StatelessWidget {
  const ChooseDriver(this.route, {super.key});

  final BusRoute route;

  @override
  Widget build(BuildContext context) {
    // Drivers join the school and leave it.
    context.watch<DirectoryStore>();
    final transport = context.watch<TransportStore>();
    final needed = transport.driverOf(route) == null;
    final free = transport.freeDrivers;
    if (context.watch<SessionStore>().me.role != Role.admin ||
        (!needed && free.isEmpty)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (free.isEmpty) ...[
            Text(
              'Every other driver has a route. Add a new driver in People '
              'first.',
              style: context.type.body,
            ),
            const SizedBox(height: 12),
            AppButton(
              'Open People',
              kind: ButtonKind.soft,
              onPressed: () => context.open(Feature.people),
            ),
          ] else
            AppButton(
              needed ? 'Choose a driver' : 'Choose someone else',
              kind: needed ? ButtonKind.soft : ButtonKind.plain,
              small: !needed,
              onPressed: () => _choose(context, free),
            ),
        ],
      ),
    );
  }

  Future<void> _choose(BuildContext context, List<Person> free) async {
    final person = await pickPerson(
      context,
      title: 'Who drives the ${route.name}?',
      from: free,
    );
    if (person == null || !context.mounted) return;
    final transport = context.read<TransportStore>();
    final me = context.read<SessionStore>().me.id;
    transport.giveRoute(route.id, person.id, by: me);
    Haptic.success(context);
    Toast.show(
      context,
      '${person.displayName} drives the ${route.name}',
      action: 'Undo',
      onAction: () => transport.giveRoute(route.id, route.driverId, by: me),
    );
  }
}
