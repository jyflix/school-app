import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';

/// Opens the details of one lesson. True when the principal wants to change it.
Future<bool> showLessonSheet(
  BuildContext context,
  DayLesson lesson,
  DateTime date,
) async =>
    await showSheet<bool>(
      context,
      builder: (_) => _LessonDetails(lesson, date),
    ) ??
    false;

class _LessonDetails extends StatelessWidget {
  const _LessonDetails(this.day, this.date);

  final DayLesson day;
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final fmt = context.fmt;
    final session = context.watch<SessionStore>();
    final directory = context.watch<DirectoryStore>();
    final clock = context.watch<SchoolClock>();
    final lesson = day.lesson;
    final period = day.period;
    final live =
        sameDay(date, clock.today) && period.contains(clock.minuteOfDay);
    final room = directory.classById(lesson.classId);
    final teacher = directory.find(day.teacherId);
    final usual = directory.nameOf(lesson.teacherId);
    final admin = session.role == Role.admin;
    final mine = session.me.id == day.teacherId;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            SubjectMark(lesson.subjectId, size: 58),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    DirectoryStore.subject(lesson.subjectId).name,
                    style: type.display.copyWith(fontSize: 28),
                  ),
                  Text(
                    '${fmt.day(date)}, ${period.label.toLowerCase()}',
                    style: type.small,
                  ),
                ],
              ),
            ),
            if (live) const Tag('Now', tone: Tone.live),
          ],
        ),
        const SizedBox(height: 18),
        Rows(
          indent: 58,
          children: [
            RowTile(
              leading: const IconMark(Symbols.schedule_rounded, quiet: true),
              title: '${fmt.bell(period.start)} to ${fmt.minute(period.end)}',
              subtitle: live
                  ? '${period.end - clock.minuteOfDay} minutes left'
                  : Fmt.minutes(period.minutes),
            ),
            if (day.needsCover)
              RowTile(
                leading: const IconMark(
                  Symbols.person_off_rounded,
                  quiet: true,
                ),
                title: 'No teacher yet',
                subtitle: directory.find(lesson.teacherId)?.active ?? false
                    ? '$usual is away. Someone will take this lesson.'
                    : '$usual has left. Someone else will take this lesson.',
              )
            else
              RowTile(
                leading: Avatar(teacher),
                title: mine ? 'You' : directory.nameOf(day.teacherId),
                subtitle: day.isCovered
                    ? 'Covering for $usual'
                    : teacher is Staff
                    ? teacher.title
                    : null,
                onTap: admin && teacher != null
                    ? () {
                        Navigator.pop(context);
                        context.open(Feature.people, arg: teacher.id);
                      }
                    : null,
              ),
            RowTile(
              leading: const IconMark(Symbols.door_front_rounded, quiet: true),
              title: lesson.room,
              subtitle: lesson.room == room.room
                  ? 'The usual room for ${room.label}'
                  : null,
            ),
            if (session.role.isStaff)
              RowTile(
                leading: const IconMark(Symbols.groups_rounded, quiet: true),
                title: room.label,
                subtitle: Fmt.count(
                  directory.studentsIn(room.id).length,
                  'student',
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),
        ..._actions(context, admin: admin, mine: mine, teacher: teacher),
      ],
    );
  }

  List<Widget> _actions(
    BuildContext context, {
    required bool admin,
    required bool mine,
    required Person? teacher,
  }) {
    void leaveFor(Feature feature, {String? arg}) {
      Navigator.pop(context);
      context.open(feature, arg: arg);
    }

    final role = context.read<SessionStore>().role;
    return [
      if (admin && day.needsCover) ...[
        AppButton(
          'Find a teacher',
          wide: true,
          icon: Symbols.swap_horiz_rounded,
          onPressed: () => leaveFor(Feature.cover),
        ),
        const SizedBox(height: 10),
      ],
      if (admin)
        AppButton(
          'Change this lesson',
          wide: true,
          kind: ButtonKind.soft,
          icon: Symbols.edit_rounded,
          onPressed: () => Navigator.pop(context, true),
        )
      else if (role == Role.teacher && mine)
        AppButton(
          'Open ${day.lesson.classId}',
          wide: true,
          kind: ButtonKind.soft,
          icon: Symbols.groups_rounded,
          onPressed: () => leaveFor(Feature.classes, arg: day.lesson.classId),
        )
      else if (teacher != null && !day.needsCover)
        AppButton(
          'Message ${teacher.displayName}',
          wide: true,
          kind: ButtonKind.soft,
          icon: Symbols.chat_bubble_rounded,
          onPressed: () {
            final thread = context.read<ChatStore>().openWith(
              context.read<SessionStore>().me.id,
              teacher.id,
            );
            leaveFor(Feature.chat, arg: thread.id);
          },
        ),
    ];
  }
}
