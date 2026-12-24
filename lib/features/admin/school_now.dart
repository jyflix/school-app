import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'school_front.dart';

/// The school right now: how many students are in, which registers are still to
/// come, and what every class is having at the minute under the sun.
class SchoolNow extends StatelessWidget {
  const SchoolNow({super.key, required this.scrubbing});

  final ValueNotifier<int?> scrubbing;

  @override
  Widget build(BuildContext context) {
    final clock = context.watch<SchoolClock>();
    final directory = context.watch<DirectoryStore>();
    final timetable = context.watch<TimetableStore>();
    final attendance = context.watch<AttendanceStore>();
    final today = clock.today;
    final school = isSchoolDay(today);
    return Section(
      title: 'In school',
      top: 22,
      action: 'Attendance',
      onAction: () => context.open(Feature.attendance),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          school ? _Count(today) : const _Closed(),
          const SizedBox(height: 14),
          ValueListenableBuilder(
            valueListenable: scrubbing,
            builder: (context, dragged, _) {
              final minute = dragged ?? clock.minuteOfDay;
              final slot = TimetableStore.periodAt(minute)?.slot;
              return SchoolFront(
                minute: minute,
                isOpen: school && TimetableStore.periodAt(minute) != null,
                onTap: (id) => context.open(Feature.timetable, arg: id),
                windows: [
                  for (final c in directory.classes)
                    (
                      classId: c.id,
                      subjectId: slot == null
                          ? null
                          : timetable
                                .lesson(c.id, today.weekday, slot)
                                ?.subjectId,
                      noTeacher:
                          slot != null &&
                          (timetable.coverFor(today, c.id, slot)?.isAssigned ==
                              false),
                      blind:
                          school &&
                          attendance.register(c.id, today) == null &&
                          TimetableStore.periodAt(minute) != null,
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Who is with a class and could take its register: whoever teaches it now,
/// else its class teacher. Null when neither is there.
Staff? _whoHas(BuildContext context, SchoolClass c) {
  final directory = context.watch<DirectoryStore>();
  final timetable = context.watch<TimetableStore>();
  final lesson = timetable.currentForClass(c.id);
  if (lesson != null && !lesson.needsCover) {
    return directory.staff(lesson.teacherId);
  }
  return timetable.isAway(c.homeroomTeacherId, timetable.clock.today)
      ? null
      : directory.staff(c.homeroomTeacherId);
}

/// How many are in, and who has not said yet.
class _Count extends StatelessWidget {
  const _Count(this.today);

  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final directory = context.watch<DirectoryStore>();
    final attendance = context.watch<AttendanceStore>();
    final marks = attendance.onDate(today);
    final classes = directory.classes;
    final missing = [
      for (final c in classes)
        if (attendance.register(c.id, today) == null) c,
    ];
    if (missing.length == classes.length) {
      final started =
          context.watch<SchoolClock>().minuteOfDay >= TimetableStore.dayStart;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('No registers yet', style: type.title),
          const SizedBox(height: 4),
          Text(
            started
                ? 'The count starts with the first class to take one.'
                : 'The count starts after the first bell, at '
                      '${context.fmt.minute(TimetableStore.dayStart)}.',
            style: type.small,
          ),
        ],
      );
    }

    final here = marks.present + marks.late;
    final away = marks.days - here;
    final taken = classes.length - missing.length;
    // One class can be asked by name; for more, the attendance page is better.
    final ask = missing.length == 1 ? _whoHas(context, missing.single) : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: Wrap(
            spacing: 10,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              CountUp(here, style: type.figure),
              Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Text(
                  missing.isEmpty
                      ? 'of ${marks.days} students'
                      : 'students so far',
                  style: type.row,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        _Beside(
          words: Text(
            missing.isEmpty
                ? 'All ${classes.length} registers are taken. '
                      '${away == 0 ? 'Nobody is away.' : '${Fmt.count(away, 'student is', 'students are')} away.'}'
                : '$taken of ${classes.length} registers taken. '
                      '${missing.length <= 2 ? '${Fmt.list([for (final c in missing) c.id])} ${missing.length == 1 ? 'is' : 'are'}' : '${missing.length} are'} '
                      'still to come.',
            style: type.small,
          ),
          button: ask == null
              ? null
              : AppButton(
                  'Ask ${ask.displayName}',
                  small: true,
                  kind: ButtonKind.soft,
                  onPressed: () {
                    final thread = context.read<ChatStore>().openWith(
                      context.read<SessionStore>().me.id,
                      ask.id,
                    );
                    context.open(Feature.chat, arg: thread.id);
                  },
                ),
        ),
      ],
    );
  }
}

/// A sentence with a button beside it, or below it when the words are large.
class _Beside extends StatelessWidget {
  const _Beside({required this.words, this.button});

  final Widget words;
  final Widget? button;

  @override
  Widget build(BuildContext context) => context.cramped
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [words, ?button],
        )
      : Row(
          spacing: 12,
          children: [
            Expanded(child: words),
            ?button,
          ],
        );
}

/// Saturday, Sunday.
class _Closed extends StatelessWidget {
  const _Closed();

  @override
  Widget build(BuildContext context) {
    final today = context.watch<SchoolClock>().today;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('No school today', style: context.type.title),
        const SizedBox(height: 4),
        Text(
          'Doors open again on '
          '${context.fmt.longDate(nextSchoolDay(today))}.',
          style: context.type.small,
        ),
      ],
    );
  }
}
