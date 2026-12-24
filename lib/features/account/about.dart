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
          ('Your changes', 'Saved on this phone only. There is no server.'),
          ('Signing in', 'Demo accounts that share one password.'),
          ('Payments', 'Practice. No card is ever charged.'),
          ('Bus positions', 'Simulated along drawn routes.'),
        ]),
      ),
      Section(
        title: 'Made with',
        child: RowTile(
          title: 'Open-source licences',
          subtitle: 'Flutter, Gabarito, Atkinson Hyperlegible, Kalam and more',
          onTap: () => showLicensePage(
            context: context,
            applicationName: 'Sundial',
            applicationVersion: version,
          ),
        ),
      ),
    ],
  );
}
