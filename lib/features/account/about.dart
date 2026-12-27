import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  static const version = '1.0.0';

  @override
  Widget build(BuildContext context) => PageFrame(
    title: 'About Sundial',
    subtitle: 'Version $version',
    children: [
      Text(
        'Sundial shows a school day the way it feels: the sun rises at first '
        'bell, sets at the last, and always sits where you are now.',
        style: context.type.body,
      ),
      const Section(
        title: 'What is real here',
        child: Facts([
          ('The school', 'Made up. Larkfield and everyone in it are invented.'),
          ('Your changes', 'Saved on this device only. There is no server.'),
          ('Signing in', 'Demo accounts that share one password.'),
          ('Payments', 'Practice. No card is ever charged.'),
          ('Bus positions', 'Simulated along drawn routes.'),
        ]),
      ),
      Section(
        title: 'Made with',
        child: Rows(
          children: [
            // Flutter trims an icon font to the icons it finds in use, but
            // ships it whole when it finds none. Without these two extra suns
            // the app is 19 MB bigger.
            const RowTile(
              title: 'Icons',
              subtitle: 'Material Symbols, the rounded ones',
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  Icon(Symbols.sunny),
                  Icon(Symbols.sunny_rounded),
                  Icon(Symbols.sunny_sharp),
                ],
              ),
            ),
            RowTile(
              title: 'Open-source licences',
              subtitle:
                  'Flutter, Gabarito, Atkinson Hyperlegible, Kalam and more',
              onTap: () => showLicensePage(
                context: context,
                applicationName: 'Sundial',
                applicationVersion: version,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
