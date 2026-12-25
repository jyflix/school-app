import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// How each kind of time off looks.
extension LeaveKindLook on LeaveKind {
  IconData get icon => switch (this) {
    LeaveKind.sick => Symbols.sick_rounded,
    LeaveKind.family => Symbols.family_restroom_rounded,
    LeaveKind.medical => Symbols.stethoscope_rounded,
    LeaveKind.personal => Symbols.person_rounded,
    LeaveKind.other => Symbols.more_horiz_rounded,
  };
}

/// The state of a request, as a tag.
class LeaveTag extends StatelessWidget implements Roomy {
  const LeaveTag(this.status, {super.key});

  final LeaveStatus status;

  @override
  Widget build(BuildContext context) => switch (status) {
    LeaveStatus.pending => const Tag(
      'Waiting',
      icon: Symbols.hourglass_empty_rounded,
    ),
    LeaveStatus.approved => const Tag(
      'Approved',
      icon: Symbols.check_circle_rounded,
      tone: Tone.good,
    ),
    LeaveStatus.declined => const Tag(
      'Declined',
      icon: Symbols.cancel_rounded,
      tone: Tone.bad,
    ),
  };
}

/// `2 days`, or less for someone who was back the same day.
String daysAway(LeaveRequest r) =>
    r.schoolDays == 0 ? 'Part of a day' : Fmt.count(r.schoolDays, 'day');

/// One thing a request would affect.
typedef LeaveEffect = ({IconData icon, String text, Tone tone});

/// What saying yes would mean: lessons to cover and meetings to call off for a
/// teacher; marks it would change, days already missed and exams in the way for
/// a student.
List<LeaveEffect> leaveEffects(
  BuildContext context, {
  required Person person,
  required DateTime from,
  required DateTime to,
}) {
  final fmt = context.fmt;
  bool within(DateTime d) =>
      !dayOf(d).isBefore(dayOf(from)) && !dayOf(d).isAfter(dayOf(to));

  if (person is Student) {
    final attendance = context.watch<AttendanceStore>();
    final summary = attendance.summary(person.id);
    final here = attendance.daysInSchool(person.id, from, to);
    final cameLate = here
        .where((d) => attendance.arrivalOf(person.id, d) != null)
        .toList();
    final changes = here.length - cameLate.length;
    final missed = summary.absent + summary.excused;
    final exams = context
        .watch<ExamStore>()
        .upcoming(person.classId)
        .where((e) => within(e.startsAt))
        .toList();
    return [
      if (changes > 0)
        (
          icon: Symbols.how_to_reg_rounded,
          text: here.length == 1
              ? 'In school ${fmt.dayInline(here.single)}. Saying yes changes '
                    'the register to excused.'
              : 'The register says ${person.firstName} was in school on '
                    '${Fmt.count(changes, 'day')}. Saying yes changes '
                    '${changes == 1 ? 'it' : 'them'} to excused.',
          tone: Tone.warn,
        ),
      for (final d in cameLate.take(1))
        (
          icon: Symbols.alarm_rounded,
          text:
              'Came in late ${fmt.dayInline(d)}, so that day stays late on the '
              'register.',
          tone: Tone.warn,
        ),
      (
        icon: Symbols.event_available_rounded,
        text: missed == 0
            ? 'No days missed this term'
            : '${Fmt.count(missed, 'day')} missed this term, '
                  '${Fmt.percent(summary.rate)} attendance',
        tone: summary.rate < .9 ? Tone.warn : Tone.plain,
      ),
      if (exams.isNotEmpty)
        (
          icon: Symbols.edit_document_rounded,
          text:
              '${exams.length == 1 ? 'Exam' : 'Exams'} in those days: '
              '${Fmt.list([for (final e in exams.take(3)) DirectoryStore.subject(e.subjectId).name])}',
          tone: Tone.warn,
        ),
    ];
  }

  final timetable = context.watch<TimetableStore>();
  final lessons = [
    for (var d = dayOf(from); !d.isAfter(dayOf(to)); d = addDays(d, 1))
      for (final l in timetable.teacherDay(person.id, d))
        (day: d, lesson: l.lesson),
  ];
  final meetings = context
      .watch<FamilyStore>()
      .slots(teacherId: person.id)
      .where((s) => s.isBooked && within(s.startsAt))
      .length;
  final days = {for (final l in lessons) l.day};
  final classes = {for (final l in lessons) l.lesson.classId}.toList()..sort();
  return [
    (
      icon: Symbols.swap_horiz_rounded,
      text: lessons.isEmpty
          ? 'No lessons to cover'
          : '${Fmt.count(lessons.length, 'lesson')} will need cover'
                '${days.length == 1 ? '' : ' over ${days.length} days'}',
      tone: lessons.isEmpty ? Tone.plain : Tone.warn,
    ),
    if (lessons.isNotEmpty)
      (
        icon: Symbols.groups_rounded,
        text:
            '${classes.length == 1 ? 'Class' : 'Classes'} '
            '${Fmt.list(classes)}, first ${fmt.dayInline(lessons.first.day)} '
            'at ${fmt.minute(TimetableStore.periodForSlot(lessons.first.lesson.slot).start)}',
        tone: Tone.plain,
      ),
    if (meetings > 0)
      (
        icon: Symbols.event_busy_rounded,
        text: meetings == 1
            ? 'A family has booked a meeting then. Saying yes calls it off and '
                  'tells them.'
            : '$meetings families have booked a meeting then. Saying yes calls '
                  'those off and tells them.',
        tone: Tone.warn,
      ),
  ];
}
