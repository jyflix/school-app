import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';

/// Where someone is meant to be at this minute.
typedef Whereabouts = ({
  String title,
  String detail,
  bool live,
  IconData icon,

  /// The class or teacher whose timetable says so, when there is one.
  String? timetable,
});

/// Works out where a student or teacher is from the timetable, today's register
/// and approved leave. Null outside school hours, and for everyone whose day
/// the app knows nothing about.
Whereabouts? whereabouts(BuildContext context, Person person) {
  final clock = context.watch<SchoolClock>();
  final now = clock.minuteOfDay;
  final period = TimetableStore.periodAt(now);
  if (!person.active || !isSchoolDay(clock.today) || period == null) {
    return null;
  }
  final until = 'until ${context.fmt.minute(period.end)}';
  final timetable = context.watch<TimetableStore>();
  final directory = context.watch<DirectoryStore>();

  Whereabouts away(String detail) => (
    title: 'Away today',
    detail: detail,
    live: false,
    icon: Symbols.event_busy_rounded,
    timetable: null,
  );
  Whereabouts pause(String detail, {String? of}) => (
    title: switch (period.kind) {
      PeriodKind.assembly => 'In assembly',
      PeriodKind.recess => 'On break',
      PeriodKind.lunch => 'At lunch',
      PeriodKind.lesson => 'Free now',
    },
    detail: detail,
    live: false,
    icon: Symbols.coffee_rounded,
    timetable: of,
  );
  String capital(String text) => text[0].toUpperCase() + text.substring(1);

  switch (person) {
    case Student s:
      final attendance = context.watch<AttendanceStore>();
      final mark = attendance.standing(s.id, clock.today);
      if (mark == AttendanceMark.absent) return away('Marked absent.');
      if (mark == AttendanceMark.excused) return away('They have leave.');
      final waiting = mark == null
          ? attendance.register(s.classId, clock.today) == null
                ? ' Today\'s register for ${s.classId} is not in yet.'
                : ' They joined ${s.classId} after today\'s register was taken.'
          : '';
      final lesson = timetable.currentForClass(s.classId);
      if (lesson == null) {
        return pause('${capital(until)}.$waiting', of: s.classId);
      }
      final teacher = directory.nameOf(lesson.teacherId);
      final alone = lesson.needsCover;
      return (
        title: DirectoryStore.subject(lesson.lesson.subjectId).name,
        detail:
            '${lesson.lesson.room}${alone ? '' : ' with $teacher'}, $until.'
            '${alone ? ' Nobody is covering for $teacher.' : ''}$waiting',
        live: true,
        icon: Symbols.location_on_rounded,
        timetable: s.classId,
      );
    case Staff s:
      if (context
          .watch<LeaveStore>()
          .staffAway(clock.today)
          .any((t) => t.id == s.id)) {
        return away('They have leave.');
      }
      final day = timetable.teacherDay(s.id, clock.today);
      if (day.isEmpty) return null;
      String name(DayLesson l) =>
          '${l.lesson.classId} '
          '${DirectoryStore.subject(l.lesson.subjectId).name}';
      final lesson = timetable.currentForTeacher(s.id);
      if (lesson == null) {
        final next = timetable.nextForTeacher(s.id);
        return pause(
          next == null
              ? 'No more lessons today.'
              : 'Next is ${name(next)} at '
                    '${context.fmt.minute(next.period.start)}, '
                    '${next.lesson.room}.',
          of: s.id,
        );
      }
      return (
        title: name(lesson),
        detail: '${lesson.lesson.room}, $until.',
        live: true,
        icon: Symbols.location_on_rounded,
        timetable: s.id,
      );
    case Guardian _:
      return null;
  }
}

/// Where someone is right now, large enough to act on.
class WhereaboutsPanel extends StatelessWidget {
  const WhereaboutsPanel(this.person, {super.key});

  final Person person;

  @override
  Widget build(BuildContext context) {
    final where = whereabouts(context, person);
    if (where == null) return const SizedBox.shrink();
    final p = context.colors;
    final type = context.type;
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Panel(
        color: where.live ? p.hill : null,
        padding: const EdgeInsets.fromLTRB(18, 15, 16, 16),
        onTap: where.timetable == null
            ? null
            : () => context.open(Feature.timetable, arg: where.timetable),
        child: Row(
          children: [
            if (where.live)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: LiveDot(size: 11),
              )
            else
              Icon(where.icon, color: p.inkSoft, size: 24),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    where.title,
                    style: type.heading.copyWith(
                      color: where.live ? Colors.white : null,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    where.detail,
                    style: type.small.copyWith(
                      color: where.live ? Colors.white : null,
                    ),
                  ),
                ],
              ),
            ),
            if (where.timetable != null)
              Icon(
                Symbols.chevron_right_rounded,
                color: where.live ? Colors.white : p.inkFaint,
              ),
          ],
        ),
      ),
    );
  }
}
