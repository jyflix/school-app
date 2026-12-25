import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'calendar_leaf.dart';
import 'looks.dart';
import 'new_event_page.dart';
export 'event_page.dart';

/// Who may add something to the calendar.
bool canPlan(Role role) =>
    const {Role.teacher, Role.admin, Role.frontDesk}.contains(role);

/// One thing in the calendar: a school event, or an exam or a meeting for
/// families.
typedef _Entry = ({
  String title,
  DateTime start,
  DateTime end,
  bool allDay,

  /// What follows the time: where it is, or who it is about.
  String place,
  Color color,
  bool going,
  VoidCallback onTap,
});

/// The school calendar: a month to look over, and what is on each day.
class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  /// Null until someone picks one. Until then the page follows the day, even
  /// when it is left open overnight.
  DateTime? _picked;
  DateTime? _month;

  List<_Entry> _entries(BuildContext context) {
    final p = context.colors;
    final session = context.watch<SessionStore>();
    final directory = context.watch<DirectoryStore>();
    final exams = context.watch<ExamStore>();
    final me = session.me;
    final children = switch (me) {
      Student s => [s],
      Guardian g => directory.childrenOf(g.id),
      _ => const <Student>[],
    };
    return [
      for (final e in context.watch<CommunityStore>().eventsFor(me.id))
        (
          title: e.title,
          start: e.startsAt,
          end: e.endsAt,
          allDay: e.allDay,
          place: e.place,
          color: e.kind.colorIn(p),
          going: e.rsvps[me.id] == Rsvp.going,
          onTap: () => context.open(Feature.calendar, arg: e.id),
        ),
      for (final c in children)
        for (final paper in exams.papers(classId: c.classId))
          (
            title: me is Guardian && children.length > 1
                ? '${c.firstName}: ${DirectoryStore.subject(paper.subjectId).name} exam'
                : '${DirectoryStore.subject(paper.subjectId).name} exam',
            start: paper.startsAt,
            end: paper.startsAt.add(Duration(minutes: paper.minutes)),
            allDay: false,
            place: paper.room,
            color: p.series[7],
            going: false,
            onTap: () => context.open(Feature.exams),
          ),
      if (me is Guardian)
        for (final s in context.watch<FamilyStore>().slots(guardianId: me.id))
          (
            title: 'Meeting with ${directory.nameOf(s.teacherId)}',
            start: s.startsAt,
            end: s.endsAt,
            allDay: false,
            place:
                'about ${directory.find(s.studentId)?.firstName ?? 'your child'}',
            color: EventKind.meeting.colorIn(p),
            going: false,
            onTap: () => context.open(Feature.meetings),
          ),
    ]..sort((a, b) => a.start.compareTo(b.start));
  }

  static bool _covers(_Entry e, DateTime day) =>
      !day.isBefore(dayOf(e.start)) && !day.isAfter(dayOf(e.end));

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final fmt = context.fmt;
    final today = dayOf(fmt.now);
    final role = context.watch<SessionStore>().role;
    final entries = _entries(context);
    final day = _picked ?? today;
    final onDay = [
      for (final e in entries)
        if (_covers(e, day)) e,
    ];
    final ahead = [
      for (final e in entries)
        if (dayOf(e.start).isAfter(day.isAfter(today) ? day : today)) e,
    ].take(6).toList();
    return PageFrame(
      title: 'Calendar',
      floating: canPlan(role)
          ? FloatingAction(
              'New event',
              icon: Symbols.add_rounded,
              onTap: () => context.push<void>(NewEventPage(day: day)),
            )
          : null,
      children: [
        MonthGrid(
          month: _month ?? day,
          first: addDays(today, -200),
          last: addDays(today, 365),
          onMonth: (m) => setState(() => _month = m),
          day: (context, date) {
            final found = [
              for (final e in entries)
                if (_covers(e, date)) e,
            ];
            return MonthDay(
              date,
              today: sameDay(date, today),
              selected: sameDay(date, day),
              quiet: date.weekday > DateTime.friday,
              dots: [for (final e in found) e.color],
              label: found.isEmpty
                  ? null
                  : Fmt.list([for (final e in found) e.title]),
              onTap: () {
                Haptic.tick(context);
                setState(() => _picked = date);
              },
            );
          },
        ),
        Section(
          title: fmt.day(day) == fmt.shortDate(day)
              ? fmt.weekday(day)
              : fmt.day(day),
          top: 18,
          child: AnimatedSwitcher(
            duration: context.motion(Motion.base),
            switchInCurve: Motion.enter,
            layoutBuilder: (current, previous) =>
                Stack(alignment: Alignment.topCenter, children: [?current]),
            child: KeyedSubtree(
              key: ValueKey(day),
              child: onDay.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        day.weekday > DateTime.friday
                            ? 'No school. Nothing planned.'
                            : 'Nothing planned.',
                        style: context.type.body.copyWith(color: p.inkSoft),
                      ),
                    )
                  : Rows(
                      indent: 26,
                      children: [
                        for (final (i, e) in onDay.indexed)
                          Reveal(order: i, child: _DayEntry(e)),
                      ],
                    ),
            ),
          ),
        ),
        if (ahead.isNotEmpty)
          Section(
            title: 'Coming up',
            child: Rows(
              indent: 60,
              children: [
                for (final e in ahead)
                  RowTile(
                    leading: DateLeaf(e.start, color: e.color),
                    title: e.title,
                    subtitle: _when(context, e),
                    trailing: e.going ? const _Going() : null,
                    onTap: e.onTap,
                  ),
              ],
            ),
          ),
        if (canPlan(role)) const SizedBox(height: 64),
      ],
    );
  }

  static String _when(BuildContext context, _Entry e) => e.allDay
      ? sameDay(e.start, e.end)
            ? 'All day, ${e.place}'
            : 'Until ${context.fmt.shortDate(e.end)}, ${e.place}'
      : '${context.fmt.time(e.start)}, ${e.place}';
}

/// Something on the chosen day, with a bar in its colour.
class _DayEntry extends StatelessWidget {
  const _DayEntry(this.entry);

  final _Entry entry;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final e = entry;
    return Pressable(
      onTap: e.onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: IntrinsicHeight(
          child: Row(
            children: [
              Container(
                width: 6,
                margin: const EdgeInsets.symmetric(vertical: 2),
                decoration: BoxDecoration(
                  color: e.color,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.title, style: context.type.row),
                    const SizedBox(height: 2),
                    Text(
                      e.allDay
                          ? 'All day, ${e.place}'
                          : '${fmt.time(e.start)} to ${fmt.time(e.end)}, '
                                '${e.place}',
                      style: context.type.small,
                    ),
                    if (e.going && context.largeText)
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: _Going(),
                      ),
                  ],
                ),
              ),
              if (e.going && !context.largeText) const _Going(),
            ],
          ),
        ),
      ),
    );
  }
}

class _Going extends StatelessWidget implements Roomy {
  const _Going();

  @override
  Widget build(BuildContext context) =>
      const Tag('Going', icon: Symbols.check_rounded, tone: Tone.good);
}
