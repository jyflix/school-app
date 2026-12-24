import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';

/// Something staff should know about a student today.
typedef StudentFlag = ({
  IconData icon,
  Tone tone,
  String text,
  String? detail,

  /// This is why they are not in class.
  bool away,

  /// Where the front desk can deal with it, and what the link says.
  (Feature, String, String)? link,
});

/// Safety first: where they are if they are not in class, who is collecting
/// them, and what they are allergic to.
List<StudentFlag> studentFlags(BuildContext context, Student student) {
  final fmt = context.fmt;
  final desk = context.watch<FrontDeskStore>();
  final visit = desk
      .healthVisits(studentId: student.id)
      .where((v) => sameDay(v.at, fmt.now))
      .firstOrNull;
  final passes = [
    for (final x in desk.passes(studentId: student.id))
      if (sameDay(x.pickupAt, fmt.now) && x.state != PassState.cancelled) x,
  ];
  return [
    if (visit != null && visit.outcome != CareOutcome.backToClass)
      (
        icon: Symbols.medical_services_rounded,
        tone: Tone.warn,
        text: visit.outcome == CareOutcome.resting
            ? 'In the sick bay'
            : 'Sent home',
        detail:
            '${visit.complaint}, '
            '${visit.outcome == CareOutcome.resting ? 'since' : 'at'} '
            '${fmt.time(visit.at)}',
        away: true,
        link: (Feature.health, student.id, 'Open health record'),
      ),
    for (final x in passes)
      (
        icon: Symbols.door_open_rounded,
        tone: Tone.warn,
        text: x.state == PassState.used
            ? 'Left at ${fmt.time(x.usedAt ?? x.pickupAt)}'
            : 'Leaves at ${fmt.time(x.pickupAt)}',
        detail: 'With ${x.pickupBy}, ${x.relation.toLowerCase()}. ${x.reason}',
        away: x.state == PassState.used,
        link: (Feature.passes, x.id, 'Open the pass'),
      ),
    if (student.allergies.isNotEmpty)
      (
        icon: Symbols.allergy_rounded,
        tone: Tone.bad,
        text:
            'Allergic to ${Fmt.list([for (final a in student.allergies) a.toLowerCase()])}',
        detail: null,
        away: false,
        link: (Feature.health, student.id, 'Open health record'),
      ),
  ];
}
