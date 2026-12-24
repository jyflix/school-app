import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/due_tag.dart';
import '../../app/lessons.dart';
import '../../app/mood.dart';
import '../../app/nav.dart';
import '../../app/today_frame.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import '../desks/leaving_early.dart';

/// A student's day: what is on, what is due, and how they are getting home.
class StudentToday extends StatefulWidget {
  const StudentToday({super.key});

  @override
  State<StudentToday> createState() => _StudentTodayState();
}

class _StudentTodayState extends State<StudentToday> {
  final _sun = ValueNotifier<int?>(null);

  @override
  void dispose() {
    _sun.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().focusStudent;
    final today = context.select((SchoolClock c) => c.today);
    final timetable = context.watch<TimetableStore>();
    final lessons = timetable.classDay(me.classId, today);
    final tomorrow = timetable.classDay(me.classId, nextSchoolDay(today));
    final homework = context.watch<HomeworkStore>();
    final due = homework.openFor(me.id);

    return TodayFrame(
      scrubbing: _sun,
      onTapMoment: (_) => context.open(Feature.timetable),
      momentAt: (minute) => lessonMoment(
        context,
        lessons,
        minute,
        after: tomorrow.isEmpty
            ? null
            : 'Next: ${DirectoryStore.subject(tomorrow.first.lesson.subjectId).name} '
                  'at ${context.fmt.minute(tomorrow.first.period.start)}',
      ),
      children: [
        LeavingEarly(me.id),
        Section(
          title: 'Due soon',
          top: 22,
          action: 'All homework',
          onAction: () => context.open(Feature.homework),
          child: due.isEmpty
              ? const EmptyState(
                  title: 'Nothing due',
                  message: 'New homework will show up here.',
                  compact: true,
                )
              : Rows(
                  indent: 58,
                  children: [
                    for (final h in due.take(3))
                      RowTile(
                        leading: SubjectMark(h.subjectId),
                        title: h.title,
                        subtitle: 'About ${Fmt.minutes(h.minutes)}',
                        trailing: DueTag(h.dueOn),
                        onTap: () => context.open(Feature.homework, arg: h.id),
                      ),
                  ],
                ),
        ),
        if (lessons.isNotEmpty)
          Section(
            title: 'Lessons',
            action: 'Week',
            onAction: () => context.open(Feature.timetable),
            child: DayTimeline(lessons, scrubbing: _sun),
          ),
        _Weather(me),
        _Later(me),
        _Board(me),
      ],
    );
  }
}

/// The daily check-in.
class _Weather extends StatelessWidget {
  const _Weather(this.me);

  final Student me;

  @override
  Widget build(BuildContext context) {
    final learning = context.watch<LearningStore>();
    final today = context.select((SchoolClock c) => c.today);
    final level = learning.moodOn(me.id, today)?.level;
    return Section(
      title: 'What is your weather today?',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MoodPicker(level: level, onPick: (l) => learning.logMood(me.id, l)),
          Unfold(
            open: level != null,
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Swap(
                      value: level,
                      child: Text(
                        level == null ? '' : moodWeather[level - 1].reply,
                        style: context.type.small,
                      ),
                    ),
                  ),
                  if (level != null && level <= 2)
                    AppButton(
                      'Talk to ${context.read<DirectoryStore>().homeroomTeacherOf(me.id).displayName}',
                      small: true,
                      kind: ButtonKind.soft,
                      onPressed: () {
                        final teacher = context
                            .read<DirectoryStore>()
                            .homeroomTeacherOf(me.id);
                        final thread = context.read<ChatStore>().openWith(
                          me.id,
                          teacher.id,
                        );
                        context.open(Feature.chat, arg: thread.id);
                      },
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Lunch, clubs and the way home, for as long as they are still to come.
class _Later extends StatelessWidget {
  const _Later(this.me);

  final Student me;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final (today, minute) = context.select(
      (SchoolClock c) => (c.today, c.minuteOfDay),
    );
    final canteen = context.watch<CanteenStore>();
    final community = context.watch<CommunityStore>();
    final pass = context
        .watch<FrontDeskStore>()
        .passes(studentId: me.id)
        .where(
          (p) => p.state != PassState.cancelled && sameDay(p.pickupAt, today),
        )
        .firstOrNull;
    if (!isSchoolDay(today) || pass?.state == PassState.used) {
      return const SizedBox.shrink();
    }
    final lunch = TimetableStore.bells.firstWhere(
      (b) => b.kind == PeriodKind.lunch,
    );
    final order = canteen.orderFor(me.id, today);
    final dishes = canteen.menuOn(today).length;
    final clubs = community
        .clubsOf(me.id)
        .where((c) => c.weekday == today.weekday && minute < c.time);
    final rows = [
      if (order != null && minute < lunch.end)
        RowTile(
          leading: IconMark(Feature.canteen.icon, quiet: true),
          title: Fmt.list([
            for (final id in order.dishIds) canteen.dish(id).name,
          ]),
          subtitle: 'Lunch at ${fmt.minute(lunch.start)}',
          trailing: canteen.clashes(order).isEmpty
              ? null
              : const Tag(
                  'Allergy',
                  icon: Symbols.warning_rounded,
                  tone: Tone.bad,
                ),
          onTap: () => context.open(Feature.canteen),
        )
      else if (order == null && minute < lunch.start && dishes > 0)
        RowTile(
          leading: IconMark(Feature.canteen.icon, quiet: true),
          title: 'Order lunch',
          subtitle: '${Fmt.count(dishes, 'thing')} on the menu',
          onTap: () => context.open(Feature.canteen),
        ),
      for (final c in clubs)
        RowTile(
          leading: IconMark(Feature.clubs.icon, quiet: true),
          title: c.name,
          subtitle: '${fmt.minute(c.time)}, ${c.place}',
          onTap: () => context.open(Feature.clubs, arg: c.id),
        ),
      if (pass != null && minute < TimetableStore.dayEnd)
        RowTile(
          leading: IconMark(Feature.gatePass.icon, quiet: true),
          title: 'Leaving at ${fmt.time(pass.pickupAt)}',
          subtitle: '${pass.pickupBy} is collecting you',
          onTap: () => context.open(Feature.gatePass, arg: pass.id),
        )
      else
        ?_busHome(context),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return Section(
      title: 'Later today',
      child: Rows(indent: 58, children: rows),
    );
  }

  /// Null for someone who does not take it today, and once it has been past
  /// their stop.
  Widget? _busHome(BuildContext context) {
    final transport = context.watch<TransportStore>();
    // Whether they take it depends on the register too.
    context.watch<AttendanceStore>();
    final route = transport.routeOfStudent(me.id);
    final stop = route?.stop(me.stopId);
    if (route == null || stop == null) return null;
    final trip = transport.trip(route.id, TripRun.afternoon);
    if (trip.dropped.contains(me.id) ||
        transport.whyAway(trip, me) != null ||
        transport.minutesTo(trip, stop.id) == null) {
      return null;
    }
    return RowTile(
      leading: IconMark(Feature.bus.icon, quiet: true),
      title: '${route.name} bus',
      subtitle:
          'At ${stop.name} by '
          '${context.fmt.minute(transport.timeAt(trip, stop))}'
          '${trip.delayMinutes > 0 ? ', ${trip.delayMinutes} min late' : ''}',
      trailing: trip.state == TripState.running
          ? const Tag('On the way', tone: Tone.live)
          : null,
      onTap: () => context.open(Feature.bus),
    );
  }
}

/// The top notice, pinned and swinging slightly.
class _Board extends StatelessWidget {
  const _Board(this.me);

  final Student me;

  @override
  Widget build(BuildContext context) {
    final community = context.watch<CommunityStore>();
    final notices = community.noticesFor(me.id);
    if (notices.isEmpty) return const SizedBox.shrink();
    final top = notices.first;
    final p = context.colors;
    return Section(
      title: 'Noticeboard',
      action: 'All notices',
      onAction: () => context.open(Feature.notices),
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Swing(
          angle: .02,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              Panel(
                onTap: () => context.open(Feature.notices, arg: top.id),
                padding: const EdgeInsets.fromLTRB(18, 24, 18, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(top.title, style: context.type.heading),
                    const SizedBox(height: 4),
                    Text(
                      top.body,
                      style: context.type.small,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Positioned(
                top: -7,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: p.accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: p.canvas, width: 2.5),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
