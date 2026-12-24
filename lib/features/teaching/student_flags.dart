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

/// Whether the signed-in member of staff is told why a student is in the sick
/// bay or leaving early: the front desk, the principal, the class teacher, and
/// whoever teaches the class or covers it today. Everyone else is only told
/// where the student is.
bool maySeeWhy(BuildContext context, Student student) {
  final me = context.watch<SessionStore>().me;
  final timetable = context.watch<TimetableStore>();
  final classId = student.classId;
  return switch (me.role) {
    Role.admin || Role.frontDesk => true,
    Role.teacher =>
      context.watch<DirectoryStore>().leadOf(classId).id == me.id ||
          timetable.teachersOf(classId).any((t) => t.teacherId == me.id) ||
          timetable.covers.any(
            (c) =>
                c.coverTeacherId == me.id &&
                c.classId == classId &&
                sameDay(c.date, context.fmt.now),
          ),
    _ => false,
  };
}

/// Safety first: where they are if they are not in class, who is collecting
/// them, and what they are allergic to.
List<StudentFlag> studentFlags(BuildContext context, Student student) {
  final fmt = context.fmt;
  final why = maySeeWhy(context, student);
  final awayToday = switch (context.watch<AttendanceStore>().standing(
    student.id,
    fmt.now,
  )) {
    AttendanceMark.absent || AttendanceMark.excused => true,
    _ => false,
  };
  final desk = context.watch<FrontDeskStore>();
  final visit = desk
      .healthVisits(studentId: student.id)
      .where((v) => sameDay(v.at, fmt.now))
      .firstOrNull;
  final passes = [
    for (final x in desk.passes(studentId: student.id))
      if (sameDay(x.pickupAt, fmt.now))
        // Nobody leaves early on a day they never came in.
        if (x.state == PassState.used ||
            (x.state == PassState.active && !awayToday))
          x,
  ];
  return [
    if (visit != null && visit.outcome != CareOutcome.backToClass)
      (
        icon: Symbols.medical_services_rounded,
        tone: Tone.warn,
        text: visit.outcome == CareOutcome.resting
            ? 'In the sick bay'
            : 'Sent home',
        detail: [
          if (why) visit.complaint,
          '${visit.outcome == CareOutcome.resting ? 'since' : 'at'} '
              '${fmt.time(visit.at)}',
        ].join(', '),
        away: true,
        link: (Feature.health, student.id, 'Open health record'),
      ),
    for (final x in passes)
      (
        icon: Symbols.door_open_rounded,
        tone: Tone.warn,
        text: x.state == PassState.used
            ? 'Left at ${fmt.time(x.usedAt ?? x.pickupAt)}'
            : x.pickupAt.isAfter(fmt.now)
            ? 'Leaves at ${fmt.time(x.pickupAt)}'
            : 'Was to leave at ${fmt.time(x.pickupAt)}',
        detail: why
            ? 'With ${x.pickupBy}, ${x.relation.toLowerCase()}. ${x.reason}'
            : null,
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
