import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/child_switch.dart';
import '../../app/contact.dart';
import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'allergy_line.dart';
import 'family_bits.dart';
import 'health_bits.dart';
import 'health_change.dart';
import 'visit_form.dart';

/// What the school needs to know in an emergency, then each visit to the sick
/// bay as a line in a diary.
class HealthCard extends StatelessWidget {
  const HealthCard(this.student, {super.key, this.forDesk = false});

  final Student student;

  /// Opened by the front desk, who can log a visit and call home.
  final bool forDesk;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final directory = context.watch<DirectoryStore>();
    final me = context.watch<SessionStore>().me;
    final visits = context.watch<FrontDeskStore>().healthVisits(
      studentId: student.id,
    );
    final own = me.id == student.id;
    return PageFrame(
      title: forDesk ? student.name : Feature.health.title,
      subtitle: forDesk ? 'Class ${student.classId}' : null,
      bottom: forDesk
          ? AppButton(
              'Log a visit',
              wide: true,
              icon: Symbols.add_rounded,
              onPressed: () => context.push(
                VisitForm(student: student),
                name: Feature.health.name,
              ),
            )
          : null,
      children: [
        const ChildSwitch(padding: EdgeInsets.only(bottom: 20)),
        SlideOnChange(
          value: student.id,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AllergyLine(student),
              const SizedBox(height: 22),
              Row(
                children: [
                  BloodDrop(student.bloodGroup),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Blood group', style: type.row),
                        Text(
                          'Told to a doctor in an emergency',
                          style: type.small,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (forDesk)
          Section(
            title: 'Call home',
            child: Rows(
              indent: 58,
              children: [
                for (final g in directory.guardiansOf(student.id))
                  RowTile(
                    leading: Avatar(g),
                    title: g.name,
                    subtitle: '${g.relation}, ${g.phone}',
                    trailing: RoundButton(
                      icon: Symbols.call_rounded,
                      label: 'Call ${g.name}',
                      color: p.accent,
                      background: p.wash,
                      fill: 1,
                      onTap: () => callNumber(context, g.phone),
                    ),
                  ),
              ],
            ),
          ),
        Section(
          title: 'Sick bay visits',
          child: visits.isEmpty
              ? Text(
                  own
                      ? 'You have not been to the sick bay this year.'
                      : '${student.firstName} has not been to the sick bay '
                            'this year.',
                  style: type.body.copyWith(color: p.inkSoft),
                )
              : VisitDiary(visits, onTap: forDesk),
        ),
        Section(
          title: 'Has something changed?',
          child: HealthChange(student, forDesk: forDesk),
        ),
      ],
    );
  }
}
