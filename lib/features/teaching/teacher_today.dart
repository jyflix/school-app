import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/lessons.dart';
import '../../app/nav.dart';
import '../../app/today_frame.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'helpers.dart';
import 'mini_room.dart';

/// A teacher's day: the register if it is waiting, their lessons, and what
/// other people need from them.
class TeacherToday extends StatefulWidget {
  const TeacherToday({super.key});

  @override
  State<TeacherToday> createState() => _TeacherTodayState();
}

class _TeacherTodayState extends State<TeacherToday> {
  final _sun = ValueNotifier<int?>(null);

  @override
  void dispose() {
    _sun.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().me;
    final today = context.select((SchoolClock c) => c.today);
    final timetable = context.watch<TimetableStore>();
    final lessons = timetable.teacherDay(me.id, today);
    final off = context.watch<LeaveStore>().leaveOn(me.id, today);
    final next = nextLesson(timetable, me.id);
    final soon = next == null || next.live
        ? null
        : 'Next: ${next.lesson.lesson.classId}, '
              '${context.fmt.dayInline(next.date)} at '
              '${context.fmt.minute(next.lesson.period.start)}';

    // The greeting in the sky has a fixed height, which text grown past 1.15
    // spills out of. The page below it still grows all the way.
    final media = MediaQuery.of(context);
    final sky = media.textScaler.clamp(maxScaleFactor: 1.15);
    final narrow = media.size.width / sky.scale(1) < 300;
    return MediaQuery(
      data: media.copyWith(textScaler: sky),
      child: TodayFrame(
        scrubbing: _sun,
        momentAt: (minute) {
          if (off != null) {
            return DayMoment(
              eyebrow: 'Today',
              title: 'You have time off',
              detail: soon ?? '',
              live: false,
            );
          }
          final moment = lessonMoment(
            context,
            lessons,
            minute,
            forTeacher: true,
            free: 'Free period',
            after: soon,
          );
          final at = _lessonAt(lessons, minute);
          if (at == null || !narrow) return moment;
          // "8B" where "Grade 8B" would lose its end.
          return DayMoment(
            eyebrow: moment.eyebrow,
            title: at.lesson.classId,
            detail: moment.detail,
            badge: moment.badge,
            live: moment.live,
          );
        },
        onTapMoment: (minute) {
          final at = _lessonAt(lessons, minute);
          at == null
              ? context.open(Feature.timetable)
              : context.open(Feature.classes, arg: at.lesson.classId);
        },
        children: [
          for (final section in [
            if (off != null)
              _WhoHasThem(me, leave: off)
            else ...[
              _RegisterPrompt(me),
              Section(
                title: 'Lessons',
                top: 26,
                action: 'Week',
                onAction: () => context.open(Feature.timetable),
                child: lessons.isEmpty
                    ? EmptyState(
                        title: 'No lessons today',
                        message: soon,
                        compact: true,
                      )
                    : DayTimeline(
                        lessons,
                        scrubbing: _sun,
                        forTeacher: true,
                        onTap: (l) => context.open(
                          Feature.classes,
                          arg: l.lesson.classId,
                        ),
                      ),
              ),
            ],
            _Waiting(me),
          ])
            MediaQuery(data: media, child: section),
        ],
      ),
    );
  }

  static DayLesson? _lessonAt(List<DayLesson> lessons, int minute) =>
      lessons.where((l) => l.period.contains(minute)).firstOrNull;
}

/// For a teacher who is off today: who takes each of their lessons.
class _WhoHasThem extends StatelessWidget {
  const _WhoHasThem(this.me, {required this.leave});

  final Person me;
  final LeaveRequest leave;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final directory = context.watch<DirectoryStore>();
    final timetable = context.watch<TimetableStore>();
    final today = context.select((SchoolClock c) => c.today);
    final covers = [
      for (final c in timetable.covers)
        if (c.absentTeacherId == me.id && sameDay(c.date, today)) c,
    ]..sort((a, b) => a.slot.compareTo(b.slot));
    return Section(
      title: 'Your lessons today',
      top: 26,
      action: Feature.leave.title,
      onAction: () => context.open(Feature.leave, arg: leave.id),
      child: covers.isEmpty
          ? const EmptyState(
              title: 'Nothing to cover',
              message: 'You have no lessons today.',
              compact: true,
            )
          : Rows(
              indent: 58,
              children: [
                for (final c in covers)
                  RowTile(
                    leading: switch (timetable.lesson(
                      c.classId,
                      today.weekday,
                      c.slot,
                    )) {
                      final lesson? => SubjectMark(lesson.subjectId),
                      null => IconMark(Feature.cover.icon, quiet: true),
                    },
                    title:
                        '${c.classId}, '
                        '${fmt.minute(TimetableStore.periodForSlot(c.slot).start)}',
                    subtitle: c.isAssigned
                        ? 'With ${directory.nameOf(c.coverTeacherId)}'
                        : 'Cover to be arranged',
                  ),
              ],
            ),
    );
  }
}

/// The one thing that cannot wait: a class sitting without a register.
class _RegisterPrompt extends StatelessWidget {
  const _RegisterPrompt(this.me);

  final Person me;

  @override
  Widget build(BuildContext context) {
    final timetable = context.watch<TimetableStore>();
    final directory = context.watch<DirectoryStore>();
    final attendance = context.watch<AttendanceStore>();
    final started = context.select(
      (SchoolClock c) => c.minuteOfDay >= TimetableStore.dayStart,
    );
    final id = registerDue(timetable, attendance, directory, me.id);
    if (id == null || !started) return const SizedBox.shrink();

    final type = context.type;
    final now = timetable.currentForTeacher(me.id)?.lesson;
    final room = now?.classId == id ? now!.room : directory.classById(id).room;
    final students = directory.studentsIn(id);
    final suggested = attendance.suggested(id, timetable.clock.today);
    final wide = MediaQuery.textScalerOf(context).scale(1) < 1.35;
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Panel(
        color: context.colors.wash,
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$id has no register', style: type.title),
                  const SizedBox(height: 4),
                  Text(
                    '${Fmt.count(students.length, 'student')} in $room',
                    style: type.small,
                  ),
                  const SizedBox(height: 16),
                  AppButton(
                    'Take the register',
                    icon: Feature.register.icon,
                    onPressed: () => context.open(Feature.register, arg: id),
                  ),
                ],
              ),
            ),
            if (wide) ...[
              const SizedBox(width: 14),
              MiniRoom([
                for (final s in students)
                  suggested[s.id] == AttendanceMark.excused
                      ? AttendanceMark.excused
                      : null,
              ], width: 88),
            ],
          ],
        ),
      ),
    );
  }
}

/// What other people are waiting for, soonest first. Only what is there.
class _Waiting extends StatelessWidget {
  const _Waiting(this.me);

  final Person me;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final directory = context.watch<DirectoryStore>();
    final clock = context.watch<SchoolClock>();
    final covers = [
      for (final c in context.watch<TimetableStore>().covers)
        if (c.coverTeacherId == me.id && !_isOver(c, clock)) c,
    ]..sort((a, b) => _start(a).compareTo(_start(b)));
    final meetings = [
      for (final s in context.watch<FamilyStore>().slots(teacherId: me.id))
        if (s.isBooked && sameDay(s.startsAt, clock.today)) s,
    ];
    final leave = context.watch<LeaveStore>().pendingFor(me.id)
      ..sort((a, b) => a.from.compareTo(b.from));
    final questions = [
      for (final d in context.watch<LearningStore>().doubts(teacherId: me.id))
        if (!d.isAnswered) d,
    ];
    final toMark = context.watch<HomeworkStore>().toMark(me.id);

    final rows = [
      for (final c in covers)
        RowTile(
          leading: IconMark(Feature.cover.icon, quiet: true),
          title:
              'Covering ${c.classId} for ${directory.nameOf(c.absentTeacherId)}',
          subtitle: fmt.dayTime(_start(c)),
          onTap: () => context.open(Feature.cover),
        ),
      if (meetings.isNotEmpty)
        RowTile(
          leading: IconMark(Feature.meetings.icon, quiet: true),
          title: '${Fmt.count(meetings.length, 'family meeting')} today',
          subtitle:
              'First at ${fmt.time(meetings.first.startsAt)} with '
              '${directory.nameOf(meetings.first.guardianId)}',
          onTap: () => context.open(Feature.meetings),
        ),
      if (leave.isNotEmpty)
        RowTile(
          leading: IconMark(Feature.approvals.icon, quiet: true),
          title: Fmt.count(
            leave.length,
            'request for time off',
            'requests for time off',
          ),
          subtitle: Fmt.list([
            for (final r in leave.take(2))
              '${directory.person(r.personId).firstName} from '
                  '${fmt.dayInline(r.from)}',
            if (leave.length > 2) '${leave.length - 2} more',
          ]),
          onTap: () => context.open(Feature.approvals),
        ),
      if (questions.isNotEmpty)
        RowTile(
          leading: IconMark(Feature.questions.icon, quiet: true),
          title: '${Fmt.count(questions.length, 'question')} to answer',
          subtitle:
              'Latest from ${directory.nameOf(questions.first.studentId)}',
          onTap: () => context.open(Feature.questions),
        ),
      if (toMark.isNotEmpty)
        RowTile(
          leading: IconMark(Feature.marking.icon, quiet: true),
          title: '${Fmt.count(toMark.length, 'piece')} of homework to mark',
          subtitle: switch (toMark.first.submittedAt) {
            final at? when sameDay(at, clock.today) => 'Handed in today',
            final at? => 'Waiting since ${fmt.dayInline(at)}',
            null => null,
          },
          onTap: () => context.open(Feature.marking),
        ),
    ];
    return Section(
      title: 'Waiting for you',
      child: rows.isEmpty
          ? const EmptyState(
              title: 'Nothing is waiting',
              message:
                  'Homework to mark, questions and requests will show up here.',
              compact: true,
            )
          : Rows(indent: 58, children: rows),
    );
  }

  static DateTime _start(Cover c) =>
      atMinute(c.date, TimetableStore.periodForSlot(c.slot).start);

  static bool _isOver(Cover c, SchoolClock clock) => !clock.now.isBefore(
    atMinute(c.date, TimetableStore.periodForSlot(c.slot).end),
  );
}
