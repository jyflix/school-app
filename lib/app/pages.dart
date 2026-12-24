import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/data.dart';
import '../features/account/account.dart';
import '../features/admin/admin.dart';
import '../features/community/community.dart';
import '../features/desks/desks.dart';
import '../features/family/family.dart';
import '../features/homework/homework.dart';
import '../features/learning/learning.dart';
import '../features/money/money.dart';
import '../features/progress/progress.dart';
import '../features/teaching/teaching.dart';
import '../features/transport/transport.dart';
import 'nav.dart';

/// Every page in the app. Each area of `features/` supplies its own.
final appPages = Pages({
  Feature.today: (_) => const _Today(),
  ...accountPages,
  ...homeworkPages,
  ...learningPages,
  ...progressPages,
  ...teachingPages,
  ...familyPages,
  ...moneyPages,
  ...adminPages,
  ...desksPages,
  ...transportPages,
  ...communityPages,
});

class _Today extends StatelessWidget {
  const _Today();

  @override
  Widget build(BuildContext context) =>
      switch (context.select((SessionStore s) => s.role)) {
        Role.student => const StudentToday(),
        Role.parent => const ParentToday(),
        Role.teacher => const TeacherToday(),
        Role.admin => const AdminToday(),
        Role.accountant => const AccountantToday(),
        Role.librarian => const LibrarianToday(),
        Role.driver => const DriverToday(),
        Role.frontDesk => const FrontDeskToday(),
      };
}
