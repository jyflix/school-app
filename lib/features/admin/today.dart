import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../app/people.dart';
import '../../app/today_frame.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import '../transport/transport.dart' show BusAlarms;
import 'applicants.dart';
import 'cover_plan.dart';
import 'school_now.dart';

/// The principal's day: the school as it is now, then whatever needs a
/// decision, then who is away, who is visiting and what has been paid.
class AdminToday extends StatefulWidget {
  const AdminToday({super.key});

  @override
  State<AdminToday> createState() => _AdminTodayState();
}

class _AdminTodayState extends State<AdminToday> {
  final _sun = ValueNotifier<int?>(null);

  @override
  void dispose() {
    _sun.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TodayFrame(
    scrubbing: _sun,
    onTapMoment: (_) => context.open(Feature.timetable),
    momentAt: (minute) => _moment(context, minute),
    children: [
      const BusAlarms(),
      SchoolNow(scrubbing: _sun),
      const _Decisions(),
      const _Away(),
      const _Visitors(),
      const _Money(),
    ],
  );

  /// The bell schedule, and any lesson at that time that nobody is teaching.
  DayMoment _moment(BuildContext context, int minute) {
    final clock = context.read<SchoolClock>();
    final timetable = context.read<TimetableStore>();
    final period = TimetableStore.periodAt(minute);
    if (!isSchoolDay(clock.today) || period == null) {
      return bellMoment(
        context,
        minute,
        after: isSchoolDay(clock.today) && clock.today.weekday != 5
            ? null
            : 'Back on Monday',
      );
    }
    final fmt = context.fmt;
    final live = minute == clock.minuteOfDay;
    final open = [
      for (final c in timetable.covers)
        if (!c.isAssigned &&
            c.slot == period.slot &&
            sameDay(c.date, clock.today))
          c,
    ];
    return DayMoment(
      eyebrow: live
          ? 'Now'
          : '${fmt.bell(period.start)} to ${fmt.minute(period.end)}',
      title: period.label,
      detail: switch (open.length) {
        0 => 'Until ${fmt.minute(period.end)}',
        1 => '${coverName(timetable, open.single)} has no teacher',
        final n => '$n lessons have no teacher',
      },
      badge: live ? '${period.end - minute} min left' : null,
      live: live,
    );
  }
}

/// Everything that waits for the principal, soonest first, and only that.
class _Decisions extends StatelessWidget {
  const _Decisions();

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().me;
    final clock = context.watch<SchoolClock>();
    final fmt = context.fmt;
    final timetable = context.watch<TimetableStore>();
    final directory = context.watch<DirectoryStore>();

    final open = coversOpen(timetable);
    final behind = timetable.lessonsLeftBehind;
    final gone = {for (final l in behind) l.teacherId}.toList();
    final alone = [
      for (final c in directory.classes)
        if (classTeacher(directory, c) == null) c,
    ];
    final community = context.watch<CommunityStore>();
    final clubs = [
      for (final c in community.clubs)
        if (community.leaderOf(c) == null) c,
    ];
    final transport = context.watch<TransportStore>();
    final buses = [
      for (final r in transport.routes)
        if (transport.driverOf(r) == null) r,
    ];
    final leave = [...context.watch<LeaveStore>().pendingFor(me.id)]
      ..sort((a, b) => a.from.compareTo(b.from));
    final waitingFamilies = [
      for (final a in context.watch<AdmissionsStore>().applicants)
        if (a.stage != AdmissionStage.enrolled) a,
    ]..sort((a, b) => a.enquiredOn.compareTo(b.enquiredOn));
    final tickets = [
      for (final t in context.watch<FrontDeskStore>().tickets())
        if (t.status != TicketStatus.solved) t,
    ];

    final rows = [
      if (open.firstOrNull case final next?)
        _Decision(
          count: open.length,
          title: open.length == 1
              ? 'lesson has no teacher'
              : 'lessons have no teacher',
          detail:
              '${coverName(timetable, next)} '
              '${sameDay(next.date, clock.today) ? 'today' : coverTime(context, next, inline: true)}, '
              'for ${directory.nameOf(next.absentTeacherId)}',
          by: sameDay(next.date, clock.today)
              ? fmt.minute(TimetableStore.periodForSlot(next.slot).start)
              : null,
          feature: Feature.cover,
        ),
      if (behind.isNotEmpty)
        _Decision(
          count: behind.length,
          title: behind.length == 1
              ? 'lesson a week needs a new teacher'
              : 'lessons a week need a new teacher',
          detail: _left(directory, gone),
          feature: Feature.timetable,
          arg: gone.first,
        ),
      if (alone.isNotEmpty)
        _Decision(
          count: alone.length,
          title: alone.length == 1
              ? 'class needs a class teacher'
              : 'classes need a class teacher',
          detail:
              '${Fmt.list([for (final c in alone) c.id])}. '
              '${_left(directory, {for (final c in alone) c.homeroomTeacherId})}',
          feature: Feature.school,
          arg: 'classes',
        ),
      if (buses.isNotEmpty)
        _Decision(
          count: buses.length,
          title: buses.length == 1
              ? 'bus has no driver'
              : 'buses have no driver',
          detail:
              '${Fmt.list([for (final r in buses) r.name])}. '
              '${_left(directory, {for (final r in buses) r.driverId})}',
          feature: Feature.transport,
          arg: buses.length == 1 ? buses.single.id : null,
        ),
      if (clubs.isNotEmpty)
        _Decision(
          count: clubs.length,
          title: clubs.length == 1
              ? 'club needs someone to run it'
              : 'clubs need someone to run them',
          detail:
              '${Fmt.list([for (final c in clubs) c.name])}. '
              '${_left(directory, {for (final c in clubs) c.leadId})}',
          feature: Feature.clubs,
          arg: clubs.length == 1 ? clubs.single.id : null,
        ),
      if (leave.isNotEmpty)
        _Decision(
          count: leave.length,
          title: leave.length == 1
              ? 'request for time off'
              : 'requests for time off',
          detail: Fmt.list([
            for (final r in leave.take(2))
              '${directory.nameOf(r.personId)} ${fmt.dayInline(r.from)}',
            if (leave.length > 2) '${leave.length - 2} more',
          ]),
          feature: Feature.approvals,
        ),
      if (waitingFamilies.firstOrNull case final first?)
        _Decision(
          count: waitingFamilies.length,
          title: waitingFamilies.length == 1
              ? 'family waiting for a place'
              : 'families waiting for a place',
          detail: switch (daysWaiting(first, clock.today)) {
            < 1 => '${first.name} asked today',
            final n =>
              '${first.name} has waited longest, ${Fmt.count(n, 'day')}',
          },
          feature: Feature.admissions,
        ),
      if (tickets.isNotEmpty)
        _Decision(
          count: tickets.length,
          title: tickets.length == 1
              ? 'open helpdesk request'
              : 'open helpdesk requests',
          detail: tickets.length == 1
              ? tickets.single.title
              : 'Newest: ${tickets.first.title}',
          feature: Feature.helpdesk,
        ),
    ];

    return Section(
      title: 'Needs a decision',
      child: rows.isEmpty
          ? const EmptyState(
              title: 'Nothing needs you',
              message:
                  'Lessons without a teacher and requests will show up here.',
              compact: true,
            )
          : Rows(children: rows),
    );
  }
}

/// `Mr Costa has left`.
String _left(DirectoryStore directory, Iterable<String> ids) =>
    '${Fmt.list([for (final id in ids) directory.nameOf(id)])} '
    '${ids.length == 1 ? 'has' : 'have'} left';

/// One line that starts with how many: `2 requests for time off`.
class _Decision extends StatelessWidget {
  const _Decision({
    required this.count,
    required this.title,
    required this.detail,
    required this.feature,
    this.arg,
    this.by,
  });

  final int count;
  final String title;
  final String detail;
  final Feature feature;

  /// What to open there.
  final String? arg;

  /// The time it has to be settled by, when that is today.
  final String? by;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final due = by == null
        ? null
        : Tag(by!, icon: Symbols.schedule_rounded, tone: Tone.warn);
    final below = context.largeText || context.cramped;
    return Pressable(
      onTap: () => context.open(feature, arg: arg),
      dip: .985,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '$count ',
                          style: type.display.copyWith(
                            color: p.accent,
                            height: 1.15,
                          ),
                        ),
                        TextSpan(text: title),
                      ],
                    ),
                    style: type.row,
                  ),
                  Text(
                    detail,
                    style: type.small,
                    maxLines: below ? 4 : 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (below && due != null)
                    Padding(padding: const EdgeInsets.only(top: 6), child: due),
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (due != null && !below)
              due
            else
              Icon(Symbols.chevron_right_rounded, color: p.inkFaint, size: 22),
          ],
        ),
      ),
    );
  }
}

/// Staff who are not in today, and whether their lessons are looked after.
class _Away extends StatelessWidget {
  const _Away();

  @override
  Widget build(BuildContext context) {
    final today = context.select((SchoolClock c) => c.today);
    final leave = context.watch<LeaveStore>();
    final timetable = context.watch<TimetableStore>();
    final away = leave.staffAway(today);
    if (!isSchoolDay(today)) return const SizedBox.shrink();
    return Section(
      title: 'Staff away today',
      child: away.isEmpty
          ? const Note(
              'Everyone is in today.',
              icon: Symbols.check_circle_rounded,
              tone: Tone.good,
            )
          : Rows(
              indent: 58,
              children: [
                for (final s in away)
                  _awayRow(context, s, leave, timetable, today),
              ],
            ),
    );
  }

  Widget _awayRow(
    BuildContext context,
    Staff s,
    LeaveStore leave,
    TimetableStore timetable,
    DateTime today,
  ) {
    final request = leave
        .madeBy(s.id)
        .where((r) => r.personId == s.id && r.covers(today))
        .firstOrNull;
    final covers = [
      for (final c in coversAhead(timetable))
        if (c.absentTeacherId == s.id && sameDay(c.date, today)) c,
    ];
    final open = covers.where((c) => !c.isAssigned).length;
    final back = request == null ? null : nextSchoolDay(request.to);
    return PersonTile(
      s,
      subtitle: [
        if (request != null) request.kind.label,
        if (back != null) 'back ${context.fmt.dayInline(back)}',
      ].join(', '),
      trailing: covers.isEmpty
          ? null
          : open == 0
          ? const Tag(
              'Covered',
              icon: Symbols.check_circle_rounded,
              tone: Tone.good,
            )
          : Tag(
              '$open to cover',
              icon: Symbols.swap_horiz_rounded,
              tone: Tone.warn,
            ),
      onTap: () => covers.isEmpty
          ? context.open(Feature.people, arg: s.id)
          : context.open(Feature.cover),
    );
  }
}

/// Everyone who signed in at the front desk and has not left.
class _Visitors extends StatelessWidget {
  const _Visitors();

  @override
  Widget build(BuildContext context) {
    final inside = context.watch<FrontDeskStore>().inside;
    final directory = context.watch<DirectoryStore>();
    if (inside.isEmpty) return const SizedBox.shrink();
    return Section(
      title: 'Visitors in the building',
      action: 'All visitors',
      onAction: () => context.open(Feature.visitors),
      child: Rows(
        indent: 58,
        children: [
          for (final v in inside.take(4))
            RowTile(
              leading: _Badge(v.badge),
              title: v.name,
              subtitle: '${v.purpose}, with ${directory.nameOf(v.hostId)}',
              trailing: Text(
                'since ${context.fmt.time(v.arrivedAt)}',
                style: context.type.caption,
              ),
            ),
          if (inside.length > 4)
            RowTile(
              title: '${inside.length - 4} more',
              onTap: () => context.open(Feature.visitors),
            ),
        ],
      ),
    );
  }
}

/// The badge a visitor is wearing, with its number.
class _Badge extends StatelessWidget {
  const _Badge(this.number);

  final int number;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Semantics(
      label: 'Badge $number',
      excludeSemantics: true,
      child: SizedBox(
        width: 44,
        child: Center(
          child: Container(
            width: 36,
            height: 44,
            decoration: BoxDecoration(
              color: p.wash,
              borderRadius: BorderRadius.circular(8),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                Container(
                  height: 13,
                  color: p.hill,
                  alignment: Alignment.center,
                  child: Container(
                    width: 12,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.canvas,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: FittedBox(
                      child: Text('$number', style: context.type.number),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// What families have paid since Monday.
class _Money extends StatelessWidget {
  const _Money();

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final today = context.select((SchoolClock c) => c.today);
    final finance = context.watch<FinanceStore>();
    final monday = schoolWeek(today).first;
    int since(DateTime from) =>
        [for (var i = 0; i < 7; i++) finance.collectedOn(addDays(from, i))]
            .fold(0, (a, b) => a + b);

    final week = since(monday);
    final before = since(addDays(monday, -7));
    final late = finance.overdue.length;
    return Section(
      title: 'Fees paid this week',
      action: 'Money report',
      onAction: () => context.open(Feature.financeReport),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          week == 0
              ? Text('Nothing yet', style: context.type.title)
              : CountUp(
                  week,
                  style: context.type.figure,
                  format: (v) => fmt.money(v.round()),
                ),
          const SizedBox(height: 4),
          Text(
            [
              if (week == 0)
                '${fmt.money(finance.collectedIn(today))} so far in '
                    '${fmt.month(today).split(' ').first}.'
              else
                'Last week it was ${fmt.money(before)}.',
              late == 0
                  ? 'No bills are overdue.'
                  : '${Fmt.count(late, 'bill is', 'bills are')} overdue.',
            ].join(' '),
            style: context.type.small,
          ),
        ],
      ),
    );
  }
}
