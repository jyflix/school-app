import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/contact.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import 'big_action.dart';

/// What to do about riders nobody has ticked.
enum LeaveChoice {
  /// They did get on, or off. Tick them and go.
  tick,

  /// Go without them, or with them still on board.
  goAnyway,

  /// They cannot get off, because they never got on.
  neverOn,
}

/// Asks about unticked riders by name before the bus leaves a stop. Null means
/// the driver would rather wait.
Future<LeaveChoice?> askAboutMissing(
  BuildContext context, {
  required List<Student> missing,
  required BusStop stop,
  required bool boarding,
}) {
  final names = [for (final s in missing) s.firstName];
  final one = missing.length == 1;
  final who = names.length <= 3
      ? Fmt.list(names)
      : Fmt.count(names.length, 'child', 'children');
  final they = one ? names.first : 'They';
  final them = one ? names.first : 'them';
  final are = one ? 'is' : 'are';
  return showSheet<LeaveChoice>(
    context,
    title: boarding
        ? '$who $are not on the bus'
        : '$who ${one ? 'has' : 'have'} not got off',
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Rows(
          indent: 62,
          children: [for (final s in missing) _Missing(s, call: boarding)],
        ),
        const SizedBox(height: 4),
        BigAction(
          boarding ? '$they $are on the bus' : '$they got off',
          icon: Symbols.check_rounded,
          onTap: () => Navigator.pop(context, LeaveChoice.tick),
        ),
        BigAction(
          boarding ? 'Leave without $them' : 'Keep $them on board',
          kind: boarding ? ButtonKind.danger : ButtonKind.soft,
          onTap: () => Navigator.pop(context, LeaveChoice.goAnyway),
        ),
        if (!boarding)
          BigAction(
            '$they ${one ? 'was' : 'were'} never on the bus',
            kind: ButtonKind.soft,
            onTap: () => Navigator.pop(context, LeaveChoice.neverOn),
          ),
        BigAction(
          'Wait at ${stop.name}',
          kind: ButtonKind.soft,
          onTap: () => Navigator.pop(context),
        ),
      ],
    ),
  );
}

class _Missing extends StatelessWidget {
  const _Missing(this.rider, {required this.call});

  final Student rider;

  /// Offers to ring home about them.
  final bool call;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final family = context.read<DirectoryStore>().guardiansOf(rider.id);
    final parent = family.firstOrNull;
    return RowTile(
      leading: Avatar(rider, size: 48),
      title: rider.name,
      subtitle: parent == null || !call
          ? null
          : '${parent.name}, ${parent.relation.toLowerCase()}',
      trailing: parent == null || !call
          ? const SizedBox.shrink()
          : RoundButton(
              icon: Symbols.call_rounded,
              label: 'Call ${parent.name}',
              size: 54,
              color: p.isDark ? p.ink : p.accent,
              background: p.wash,
              fill: 1,
              onTap: () => callNumber(context, parent.phone),
            ),
    );
  }
}
