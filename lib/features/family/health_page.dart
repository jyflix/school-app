import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/child_switch.dart';
import '../../app/nav.dart';
import '../../data/data.dart';
import 'family_bits.dart';
import 'health_card.dart';
import 'sick_bay.dart';

/// Health: one student's card for them and their parents, the sick bay for the
/// front desk.
class HealthPage extends StatelessWidget {
  const HealthPage({super.key, this.id});

  /// A student to show.
  final String? id;

  @override
  Widget build(BuildContext context) {
    final role = context.watch<SessionStore>().role;
    final desk = role == Role.frontDesk;
    if (desk && id == null) return const SickBay();
    if (role.isStaff && !desk) {
      return const GonePage(
        Feature.health,
        title: 'Nothing to show here',
        message:
            'A health card is for the student, their parents and the front '
            'desk.',
      );
    }
    return StudentScope(
      id: id,
      title: Feature.health.title,
      builder: (context, student) => HealthCard(student, forDesk: desk),
    );
  }
}
