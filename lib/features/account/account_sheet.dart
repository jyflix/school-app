import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../app/people.dart';
import '../../app/sun_reveal.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'crowd.dart';
import 'crowd_motion.dart';
import 'crowd_plan.dart';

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
                  WholeWords(me.name, style: context.type.title),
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
        // Up here it is in sight on a small screen, too.
        Section(
          title: SwitchPerson.title,
          top: 16,
          action: 'Sign out',
          onAction: () => signOut(page),
          child: const SwitchPerson(),
        ),
      ],
    );
  },
);

Future<void> showSwitchPerson(BuildContext context) => showSheet<void>(
  context,
  title: SwitchPerson.title,
  builder: (_) => const SwitchPerson(),
);

/// Everybody you can be, as on the first screen, with the sun behind who you are
/// now. Tapping someone swaps the whole app over to them.
class SwitchPerson extends StatelessWidget {
  const SwitchPerson({super.key});

  static const title = 'Switch person';

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionStore>();
    final directory = context.watch<DirectoryStore>();
    final people = [
      for (final role in Role.values)
        if (role == session.role)
          session.me
        else if (demoAccount(directory, role) case final p when p.active)
          p,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Tap someone to see their app.', style: context.type.small),
        const SizedBox(height: 12),
        _Faces(
          people,
          me: people.indexOf(session.me),
          // Whoever leaves the school takes their place along.
          key: ValueKey([for (final person in people) person.id].join()),
        ),
      ],
    );
  }
}

class _Faces extends StatefulWidget {
  const _Faces(this.people, {super.key, required this.me});

  final List<Person> people;
  final int me;

  @override
  State<_Faces> createState() => _FacesState();
}

class _FacesState extends State<_Faces> with SingleTickerProviderStateMixin {
  late final _roles = [for (final person in widget.people) person.role];
  late final _crowd = CrowdMotion(
    vsync: this,
    hours: [for (final role in _roles) role.hour],
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _crowd
      ..calm = context.calm
      ..arrive(picked: widget.me);
  }

  @override
  void dispose() {
    _crowd.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final dark = brightness == Brightness.dark;
    final hour = _roles[widget.me].hour;
    final sun = SkyColors.at(hour, dark: dark).sun;
    return LayoutBuilder(
      builder: (context, box) {
        final names = [for (final role in _roles) role.label];
        final style = context.type.row.copyWith(
          color: Colors.white,
          fontSize: 15,
        );
        final fit =
            CrowdFit.options(
                  context,
                  names: names,
                  style: style,
                  width: box.maxWidth - 16,
                )
                // As many side by side as there is room for, but not eight
                // little ones.
                .where((fit) => fit.across > 2 && fit.pitch >= 72)
                .firstOrNull ??
            CrowdFit.stripes(
              context,
              names: names,
              style: style,
              width: box.maxWidth - 32,
              room: 56.0 * (names.length + 1),
            );
        // Small enough to leave the way out in sight below it.
        final plan = CrowdPlan(fit.upTo(.76), width: box.maxWidth);
        _crowd.arrange(plan);
        return ClipRRect(
          borderRadius: BorderRadius.circular(Corners.panel),
          child: CustomPaint(
            painter: SkyPainter(
              t: hour,
              arc: SunArc(
                width: box.maxWidth,
                top: 0,
                horizon: plan.hills.first.crest,
              ),
              light: plan.sunBehind(widget.me),
              hill: Colors.transparent,
              hillShade: Colors.transparent,
              dark: dark,
              showClouds: false,
              showHills: false,
            ),
            child: SizedBox(
              height: plan.height,
              child: Crowd(
                roles: _roles,
                plan: plan,
                motion: _crowd,
                land: Land.of(_roles, brightness),
                sun: () => sun,
                picked: widget.me,
                once: true,
                onPick: (context, i) => switchTo(context, widget.people[i].id),
              ),
            ),
          ),
        );
      },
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
