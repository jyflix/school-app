import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'child_status.dart';
import 'family_bits.dart';

final lunchBell = TimetableStore.bells.firstWhere(
  (b) => b.kind == PeriodKind.lunch,
);

/// How the next school day starts for a class: `Monday: Maths at 8:20 am`. Null
/// when nothing is on the timetable.
String? nextFirstLesson(BuildContext context, String classId) {
  final day = nextSchoolDay(context.select((SchoolClock c) => c.today));
  final first = context
      .watch<TimetableStore>()
      .classDay(classId, day)
      .firstOrNull;
  if (first == null) return null;
  final fmt = context.fmt;
  return '${fmt.day(day)}: '
      '${DirectoryStore.subject(first.lesson.subjectId).name} at '
      '${fmt.minute(first.period.start)}';
}

/// Something still to come, and the minute of the day it is for.
typedef _Coming = ({int minute, Widget row});

/// What a student still has to come today, soonest first: lunch, clubs and the
/// way home. A parent finds the meetings they have booked here as well.
///
/// Students and parents read this same list, so that neither is told of
/// something that is over, or that the student will not be there for.
class LaterToday extends StatelessWidget {
  const LaterToday(this.student, {super.key});

  final Student student;

  @override
  Widget build(BuildContext context) {
    final coming = [
      ..._meetings(context),
      if (ChildStatus.of(context, student).dayGoesOn) ...[
        ?_lunch(context),
        ..._clubs(context),
        ?_wayHome(context),
      ],
    ]..sort((a, b) => a.minute.compareTo(b.minute));
    if (coming.isEmpty) return const SizedBox.shrink();
    return Section(
      title: 'Later today',
      child: Rows(indent: 58, children: [for (final c in coming) c.row]),
    );
  }

  /// The parent's own, whichever child they are looking at.
  List<_Coming> _meetings(BuildContext context) {
    final me = context.watch<SessionStore>().me;
    if (me is! Guardian) return const [];
    final today = context.select((SchoolClock c) => c.today);
    final directory = context.watch<DirectoryStore>();
    return [
      for (final s in context.watch<FamilyStore>().slots(guardianId: me.id))
        if (sameDay(s.startsAt, today))
          (
            minute: minuteOf(s.startsAt),
            row: RowTile(
              leading: IconMark(Feature.meetings.icon, quiet: true),
              title: 'Meeting with ${directory.nameOf(s.teacherId)}',
              subtitle:
                  '${context.fmt.time(s.startsAt)}, about '
                  '${directory.find(s.studentId)?.firstName ?? 'your child'}',
              onTap: () => context.open(Feature.meetings),
            ),
          ),
    ];
  }

  _Coming? _lunch(BuildContext context) {
    final (today, minute) = _now(context);
    if (!_stays(context, lunchBell.start)) return null;
    final canteen = context.watch<CanteenStore>();
    final order = canteen.orderFor(student.id, today);
    final at = context.fmt.minute(lunchBell.start);
    void open() => context.open(Feature.canteen, arg: student.id);
    if (order == null) {
      if (!canteen.isOpen(today) || canteen.menuOn(today).isEmpty) return null;
      return (
        minute: lunchBell.start,
        row: ActionRow(
          leading: IconMark(Feature.canteen.icon, quiet: true),
          title: 'No lunch ordered',
          detail: 'Lunch is at $at',
          action: 'Order',
          onAction: open,
        ),
      );
    }
    if (minute >= lunchBell.end) return null;
    return (
      minute: lunchBell.start,
      row: RowTile(
        leading: IconMark(Feature.canteen.icon, quiet: true),
        title: Fmt.list([
          for (final id in order.dishIds) canteen.dish(id).name,
        ]),
        subtitle: 'Lunch at $at',
        trailing: canteen.clashes(order).isEmpty
            ? null
            : const Tag(
                'Allergy',
                icon: Symbols.warning_rounded,
                tone: Tone.bad,
              ),
        onTap: open,
      ),
    );
  }

  List<_Coming> _clubs(BuildContext context) {
    final (today, minute) = _now(context);
    return [
      for (final c in context.watch<CommunityStore>().clubsOf(student.id))
        if (c.weekday == today.weekday &&
            minute < c.time &&
            _stays(context, c.time))
          (
            minute: c.time,
            row: RowTile(
              leading: IconMark(Feature.clubs.icon, quiet: true),
              title: c.name,
              subtitle: '${context.fmt.minute(c.time)}, ${c.place}',
              onTap: () => context.open(Feature.clubs, arg: c.id),
            ),
          ),
    ];
  }

  /// The bus and its stop, or whoever comes for them instead.
  _Coming? _wayHome(BuildContext context) {
    final fmt = context.fmt;
    final own = context.watch<SessionStore>().me.id == student.id;
    final (today, minute) = _now(context);
    // Who takes the bus depends on the register too.
    context.watch<AttendanceStore>();
    final transport = _riders(context);
    if (transport.collection(student.id, today) case final pass?) {
      // A student reads this at the top of the page.
      if (own) return null;
      return (
        minute: minuteOf(pass.pickupAt),
        row: RowTile(
          leading: IconMark(Feature.gatePass.icon, quiet: true),
          title: '${pass.pickupBy} is collecting',
          subtitle: 'At ${fmt.time(pass.pickupAt)}, code ${pass.code}',
          onTap: () => context.open(Feature.gatePass, arg: pass.id),
        ),
      );
    }

    final route = transport.routeOfStudent(student.id);
    final stop = route?.stop(student.stopId);
    final trip = route == null
        ? null
        : transport.trip(route.id, TripRun.afternoon);
    final away = trip == null ? null : transport.whyAway(trip, student);
    if (trip == null || stop == null || away != null) {
      if (minute >= TimetableStore.dayEnd) return null;
      final ends = 'School ends at ${fmt.minute(TimetableStore.dayEnd)}';
      return (
        minute: TimetableStore.dayEnd,
        row: RowTile(
          leading: const IconMark(Symbols.home_rounded, quiet: true),
          title: away == null ? ends : 'Not taking the bus',
          subtitle: away == null ? 'No bus pass this term' : ends,
          onTap: () => context.open(Feature.bus),
        ),
      );
    }

    final due = transport.minutesTo(trip, stop.id) != null;
    // One that has not set off yet is late, not over.
    if (trip.dropped.contains(student.id) ||
        !due && trip.state != TripState.waiting ||
        transport.neverRan(trip)) {
      return null;
    }
    final home = transport.timeAt(trip, stop);
    // A club after school and the bus cannot both be right. The family knows
    // which it is.
    final club = context
        .watch<CommunityStore>()
        .clubsOf(student.id)
        .where(
          (c) => c.weekday == today.weekday && c.time >= TimetableStore.dayEnd,
        )
        .firstOrNull;
    return (
      minute: home,
      row: RowTile(
        leading: IconMark(Feature.bus.icon, quiet: true),
        title: '${route!.name} bus',
        subtitle: [
          due
              ? 'At ${stop.name} by ${fmt.minute(home)}'
              : 'Was due at ${stop.name} at ${fmt.minute(home)}',
          if (trip.delayMinutes > 0) 'running ${trip.delayMinutes} min late',
          if (club != null)
            'unless ${own ? 'you stay' : '${student.firstName} stays'} for '
                '${club.name}',
        ].join(', '),
        trailing: trip.state == TripState.running
            ? const Tag('On the way', tone: Tone.live)
            : null,
        onTap: () => context.open(Feature.bus),
      ),
    );
  }

  static (DateTime, int) _now(BuildContext context) =>
      context.select((SchoolClock c) => (c.today, c.minuteOfDay));

  /// Who is on a bus changes with what the front desk knows as well.
  static TransportStore _riders(BuildContext context) {
    context.watch<FrontDeskStore>();
    return context.watch<TransportStore>();
  }

  /// Whether they are still at school then, and not collected before it.
  bool _stays(BuildContext context, int minute) =>
      _riders(context).staysUntil(student.id, _now(context).$1, minute);
}
