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
  final desk = context.watch<FrontDeskStore>();
  final where = context.watch<TransportStore>().whereabouts(student.id);
  return [
    if (where case Collected(:final pass, :final at))
      _leaving(pass, 'Left at ${fmt.time(at)}', why: why, away: true),
    if (where case SentHome(:final visit, :final at))
      _ill(visit, 'Sent home at ${fmt.time(at)}', why ? visit.complaint : null),
    if (where case InSickBay(:final visit))
      _ill(
        visit,
        'In the sick bay',
        [if (why) visit.complaint, 'since ${fmt.time(visit.at)}'].join(', '),
      ),
    // Nobody leaves early on a day they never came in.
    if (where is! Away)
      for (final x in desk.passes(studentId: student.id))
        if (x.state == PassState.active && sameDay(x.pickupAt, fmt.now))
          _leaving(
            x,
            x.pickupAt.isAfter(fmt.now)
                ? 'Leaves at ${fmt.time(x.pickupAt)}'
                : 'Was to leave at ${fmt.time(x.pickupAt)}',
            why: why,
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

StudentFlag _leaving(
  GatePass pass,
  String text, {
  required bool why,
  bool away = false,
}) => (
  icon: Symbols.door_open_rounded,
  tone: Tone.warn,
  text: text,
  detail: why
      ? 'With ${pass.pickupBy}, ${pass.relation.toLowerCase()}. ${pass.reason}'
      : null,
  away: away,
  link: (Feature.passes, pass.id, 'Open the pass'),
);

StudentFlag _ill(HealthVisit visit, String text, String? detail) => (
  icon: Symbols.medical_services_rounded,
  tone: Tone.warn,
  text: text,
  detail: detail,
  away: true,
  link: (Feature.health, visit.studentId, 'Open health record'),
);
