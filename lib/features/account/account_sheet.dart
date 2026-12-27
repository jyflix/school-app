import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../app/people.dart';
import '../../app/sun_reveal.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'icon_grid.dart';
import 'role_disc.dart';

/// Opened from the avatar on Today: your pages, and every other role to look at
/// the school as.
Future<void> showAccountSheet(BuildContext page) => showSheet<void>(
  page,
  builder: (context) {
    final me = context.watch<SessionStore>().me;
    void go(Feature feature) {
      Navigator.pop(context);
      page.open(feature);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Avatar(me, size: 60),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(me.name, style: context.type.title),
                  Text(describe(context, me), style: context.type.small),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Rows(
          indent: 58,
          children: [
            for (final f in [Feature.profile, Feature.idCard, Feature.settings])
              RowTile(
                leading: IconMark(f.icon, quiet: true),
                title: f.title,
                onTap: () => go(f),
              ),
          ],
        ),
        const SizedBox(height: 18),
        const RoleGrid(),
        const SizedBox(height: 22),
        AppButton(
          'Sign out',
          wide: true,
          kind: ButtonKind.soft,
          icon: Symbols.logout_rounded,
          onPressed: () => signOut(page),
        ),
      ],
    );
  },
);

/// Every role, with the sun behind the one you are now. Tapping another swaps
/// the whole app over to it.
class RoleGrid extends StatelessWidget {
  const RoleGrid({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionStore>();
    final directory = context.watch<DirectoryStore>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Switch role', style: context.type.heading),
        const SizedBox(height: 14),
        IconGrid(
          room: 74,
          most: 4,
          children: [
            for (final role in Role.values)
              if (role == session.role)
                _RoleButton(role)
              else if (demoAccount(directory, role) case final p when p.active)
                _RoleButton(role, onTap: (at) => switchTo(at, p.id)),
          ],
        ),
      ],
    );
  }
}

class _RoleButton extends StatelessWidget {
  const _RoleButton(this.role, {this.onTap});

  final Role role;

  /// Null for the role you are now.
  final ValueChanged<BuildContext>? onTap;

  @override
  Widget build(BuildContext context) {
    final mine = onTap == null;
    return Pressable(
      onTap: mine ? null : () => onTap!(context),
      selected: mine,
      dip: .9,
      radius: 16,
      child: Column(
        children: [
          RoleDisc(role, size: 56, picked: mine),
          const SizedBox(height: 7),
          IconName(role.label, strong: mine),
        ],
      ),
    );
  }
}

/// Becomes someone else, opening their app from the widget that was tapped.
void switchTo(BuildContext context, String personId) {
  final session = context.read<SessionStore>();
  SunReveal.run(context, () => session.signInAs(personId));
}

void signOut(BuildContext context) {
  final session = context.read<SessionStore>();
  final size = MediaQuery.sizeOf(context);
  SunReveal.run(
    context,
    session.signOut,
    origin: Offset(size.width / 2, size.height),
  );
}
