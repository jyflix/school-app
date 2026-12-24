import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../app/people.dart';
import '../../app/sun_reveal.dart';
import '../../core/core.dart';
import '../../data/data.dart';

/// Opened from the avatar on Today: your pages, and a quick way to see the
/// school through someone else's eyes.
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
        const RoleStrip(),
        const SizedBox(height: 14),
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

/// One face per role. Tapping one swaps the whole app over to them.
class RoleStrip extends StatelessWidget {
  const RoleStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionStore>();
    final directory = context.watch<DirectoryStore>();
    final type = context.type;
    final faces = [
      for (final role in Role.values)
        if (role == session.role)
          session.me
        else if (demoAccount(directory, role) case final p when p.active)
          p,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Look around as', style: type.heading),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final person in faces)
                Builder(
                  builder: (context) => Pressable(
                    onTap: person.id == session.me.id
                        ? null
                        : () => switchTo(context, person.id),
                    selected: person.id == session.me.id,
                    dip: .9,
                    label: person.role.label,
                    excludeChildSemantics: true,
                    child: SizedBox(
                      width: 80,
                      child: Column(
                        children: [
                          Avatar(
                            person,
                            size: 54,
                            live: person.id == session.me.id,
                          ),
                          const SizedBox(height: 6),
                          WholeWords(
                            person.role.label,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            style: type.caption.copyWith(
                              color: context.colors.ink,
                              height: 1.15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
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
