import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/child_switch.dart';
import '../../app/lessons.dart';
import '../../app/nav.dart';
import '../../app/today_frame.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'child_status.dart';
import 'day_path.dart';
import 'family_bits.dart';
import 'parent_later.dart';
import 'parent_tasks.dart';

/// A parent's day: where their child is, what needs them, and the way home.
class ParentToday extends StatefulWidget {
  const ParentToday({super.key});

  @override
  State<ParentToday> createState() => _ParentTodayState();
}

class _ParentTodayState extends State<ParentToday> {
  final _sun = ValueNotifier<int?>(null);

  @override
  void dispose() {
    _sun.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final child = context.watch<SessionStore>().focusStudent;
    final today = context.select((SchoolClock c) => c.today);
    final timetable = context.watch<TimetableStore>();
    final lessons = timetable.classDay(child.classId, today);
    final next = timetable.classDay(child.classId, nextSchoolDay(today));
    final status = ChildStatus.of(context, child);
    final after = next.isEmpty
        ? null
        : 'Next: ${DirectoryStore.subject(next.first.lesson.subjectId).name} '
              'at ${context.fmt.minute(next.first.period.start)}';

    return TodayFrame(
      scrubbing: _sun,
      onTapMoment: (_) => context.open(Feature.timetable),
      momentAt: (minute) {
        if (lessons.isEmpty) {
          return DayMoment(
            eyebrow: context.fmt.weekday(today),
            title: 'No school today',
            detail: after ?? '',
            live: false,
          );
        }
        final m = lessonMoment(context, lessons, minute, after: after);
        // The class carries on without a child who is away.
        final who = status.inSchool ? child.firstName : child.classId;
        return DayMoment(
          eyebrow: m.live ? '$who, now' : '$who, ${_lower(m.eyebrow)}',
          title: m.title,
          detail: m.detail,
          badge: m.badge,
          live: m.live,
        );
      },
      children: [
        const ChildSwitch(padding: EdgeInsets.only(top: 18)),
        SlideOnChange(
          value: child.id,
          child: _Standing(child: child, status: status, lessons: lessons),
        ),
        SlideOnChange(value: child.id, child: _NeedsYou(child)),
        if (lessons.isEmpty)
          const SizedBox.shrink()
        else
          Section(
            title: 'Lessons',
            action: 'Week',
            onAction: () => context.open(Feature.timetable),
            child: SlideOnChange(
              value: child.id,
              child: DayTimeline(lessons, scrubbing: _sun),
            ),
          ),
        if (status.dayGoesOn) LaterToday(child) else const SizedBox.shrink(),
        SlideOnChange(value: child.id, child: LatestNotice(child)),
      ],
    );
  }

  static String _lower(String s) =>
      s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);
}

/// The answer to "is everything all right?", then the shape of the day.
class _Standing extends StatelessWidget {
  const _Standing({
    required this.child,
    required this.status,
    required this.lessons,
  });

  final Student child;
  final ChildStatus status;
  final List<DayLesson> lessons;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final ink = switch (status.tone) {
      Tone.good => p.goodText,
      Tone.warn => p.warnText,
      Tone.bad => p.badText,
      _ => p.inkSoft,
    };
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(status.icon, color: ink, fill: 1, size: 28),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        status.title,
                        style: type.display.copyWith(fontSize: 27),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  status.detail,
                  style: type.body.copyWith(color: p.inkSoft),
                ),
              ],
            ),
          ),
          if (lessons.isNotEmpty && status.where != Whereabouts.away) ...[
            const SizedBox(height: 10),
            DayPath(
              stops: _stops(context),
              now: context.select((SchoolClock c) => c.minuteOfDay),
            ),
          ],
        ],
      ),
    );
  }

  List<PathStop> _stops(BuildContext context) {
    final today = context.select((SchoolClock c) => c.today);
    final transport = context.watch<TransportStore>();
    final attendance = context.watch<AttendanceStore>();
    final canteen = context.watch<CanteenStore>();
    final route = transport.routeOfStudent(child.id);
    final stop = route?.stop(child.stopId);
    final mark = attendance.markFor(child.id, today);
    final taken = attendance.register(child.classId, today)?.takenAt;
    final desk = context.watch<FrontDeskStore>();
    final pass = transport.collection(child.id, today);
    final morning = route == null
        ? null
        : transport.trip(route.id, TripRun.morning);
    final afternoon = route == null
        ? null
        : transport.trip(route.id, TripRun.afternoon);
    final leaves = pass?.usedAt ?? pass?.pickupAt;
    // The bus brings them before anyone takes the register.
    final brought = morning != null && morning.boarded.contains(child.id)
        ? morning.finishedAt
        : null;
    // So does the front desk, for a child who came late.
    final late = desk
        .latesOn(today)
        .where((l) => l.studentId == child.id)
        .firstOrNull;
    final came = brought ?? late?.at ?? taken;
    // Only the buses they were on, or still mean to take.
    final rodeIn =
        morning != null &&
        transport.whyAway(morning, child) == null &&
        (brought != null || morning.state != TripState.finished);
    final ridesHome =
        afternoon != null && transport.whyAway(afternoon, child) == null;
    return [
      if (stop != null && rodeIn)
        (
          icon: Symbols.directions_bus_rounded,
          label: 'Bus',
          minute: transport.timeAt(morning, stop),
          done: morning.boarded.contains(child.id),
          tone: Tone.accent,
        ),
      (
        icon: switch (mark) {
          AttendanceMark.absent ||
          AttendanceMark.excused => Symbols.close_rounded,
          AttendanceMark.late => Symbols.schedule_rounded,
          AttendanceMark.present => Symbols.check_rounded,
          null => Symbols.school_rounded,
        },
        label: 'School',
        minute: came == null
            ? TimetableStore.dayStart
            : came.hour * 60 + came.minute,
        done: mark != null || brought != null,
        tone: switch (mark) {
          AttendanceMark.absent => Tone.bad,
          AttendanceMark.late => Tone.warn,
          AttendanceMark.present => Tone.good,
          _ => Tone.accent,
        },
      ),
      if (pass == null || leaves!.hour * 60 + leaves.minute > _lunch.end)
        (
          icon: Symbols.lunch_dining_rounded,
          label: 'Lunch',
          minute: _lunch.start,
          done: canteen.orderFor(child.id, today) != null || status.inSchool,
          tone: Tone.accent,
        ),
      if (pass != null)
        (
          icon: Symbols.door_open_rounded,
          label: 'Leaves',
          minute: leaves!.hour * 60 + leaves.minute,
          done: pass.usedAt != null,
          tone: Tone.accent,
        )
      else
        (
          icon: Symbols.home_rounded,
          label: 'Home',
          minute: stop != null && ridesHome
              ? transport.timeAt(afternoon, stop)
              : TimetableStore.dayEnd,
          done: afternoon?.dropped.contains(child.id) ?? false,
          tone: Tone.good,
        ),
    ];
  }

  static final _lunch = TimetableStore.bells.firstWhere(
    (b) => b.kind == PeriodKind.lunch,
  );
}

/// What only a parent can do, and a word about their other children.
class _NeedsYou extends StatelessWidget {
  const _NeedsYou(this.child);

  final Student child;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final session = context.watch<SessionStore>();
    final tasks = ParentTask.of(context, child);
    final others = [
      for (final c in context.watch<DirectoryStore>().childrenOf(session.me.id))
        if (c.id != child.id)
          if (ParentTask.of(context, c) case final needs when needs.isNotEmpty)
            (child: c, needs: needs),
    ];
    return Section(
      title: 'Needs you',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (tasks.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  DrawnTick(color: p.goodText, size: 26),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Nothing for ${child.firstName} today.',
                      style: type.body.copyWith(color: p.inkSoft),
                    ),
                  ),
                ],
              ),
            )
          else
            Rows(
              indent: 58,
              children: [
                for (final t in tasks)
                  ActionRow(
                    leading: IconMark(t.icon, quiet: true),
                    title: t.title,
                    detail: t.detail,
                    tone: t.late ? Tone.bad : Tone.plain,
                    action: t.action,
                    onAction: t.onTap,
                  ),
              ],
            ),
          for (final o in others)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Panel(
                radius: Corners.tile,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                onTap: () => session.pickChild(o.child.id),
                child: Row(
                  children: [
                    Avatar(o.child, size: 36),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '${o.child.firstName} has ${TaskKind.sum(o.needs)}',
                        style: type.small.copyWith(color: p.ink),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Symbols.chevron_right_rounded,
                      color: p.inkFaint,
                      size: 22,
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
