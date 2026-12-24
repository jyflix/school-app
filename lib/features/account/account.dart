import '../../app/nav.dart';
import 'about.dart';
import 'id_card.dart';
import 'inbox.dart';
import 'more.dart';
import 'profile.dart';
import 'settings.dart';

export 'student_today.dart';

/// Pages about the signed-in person and the app itself.
final accountPages = <Feature, PageBuilder>{
  Feature.more: (_) => const MorePage(),
  Feature.inbox: (_) => const InboxPage(),
  Feature.profile: (_) => const ProfilePage(),
  Feature.idCard: (_) => const IdCardPage(),
  Feature.settings: (_) => const SettingsPage(),
  Feature.about: (_) => const AboutPage(),
};
