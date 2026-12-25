import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/child_switch.dart';
import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'attendance_facts.dart';

/// One student's term: how often they were in, and every day of it.
class StudentAttendance extends StatelessWidget {
  const StudentAttendance(this.student, {super.key});

  final Student student;

  @override
  Widget build(BuildContext context) {
    final role = context.watch<SessionStore>().role;
    final attendance = context.watch<AttendanceStore>();
    final today = context.select((SchoolClock c) => c.today);
    final type = context.type;
    final sum = attendance.summary(student.id);
    final streak = attendance.streak(student.id);
    return PageFrame(
      title: Feature.attendance.title,
      subtitle: role.isStaff
          ? '${student.name}, '
                '${context.watch<DirectoryStore>().classById(student.classId).label}'
          : null,
      bottom: role == Role.parent
          ? AppButton(
              'Report an absence',
              icon: Symbols.event_busy_rounded,
              wide: true,
              onPressed: () => context.open(Feature.leave),
            )
          : null,
      children: slideToChild(student, [
        if (role == Role.parent) const ChildSwitch(),
        _TodayMark(
          name: role == Role.student ? null : student.firstName,
          mark: attendance.standing(student.id, today),
          cameIn: attendance.arrivalOf(student.id, today)?.at,
          joinedAfter: attendance.register(student.classId, today) != null,
          left: switch (context.watch<TransportStore>().whereabouts(
            student.id,
          )) {
            Collected() || SentHome() || OnBus() || OffBus() => true,
            _ => false,
          },
          school: isSchoolDay(today),
        ),
        const SizedBox(height: 22),
        if (sum.days == 0)
          const EmptyState(
            title: 'No registers yet',
            message: 'The first one this term will show up here.',
            compact: true,
          )
        else ...[
          Center(
            child: SunMeter(
              sum.rate,
              width: 252,
              label: 'In school this term',
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Already large, and the arc leaves no room to grow.
                  MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.1,
                    child: CountUp(
                      sum.rate * 100,
                      format: (v) => '${v.round()}%',
                      style: type.figure.copyWith(fontSize: 54),
                    ),
                  ),
                  Text('of days in school', style: type.small),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          _Facts([
            Stat(
              label: 'In a row',
              value: '$streak',
              detail: streak == 1 ? 'day on time' : 'days on time',
              tone: streak >= 10 ? Tone.good : Tone.plain,
            ),
            Stat(
              label: 'Missed',
              value: '${sum.absent + sum.excused}',
              detail: 'of ${Fmt.count(sum.days, 'day')}',
            ),
            Stat(
              label: 'Late',
              value: '${sum.late}',
              detail: sum.late == 1 ? 'morning' : 'mornings',
            ),
          ]),
        ],
        const SizedBox(height: 30),
        _Days(key: ValueKey(student.id), student: student, today: today),
      ]),
    );
  }
}

/// Counts side by side, or one to a line when the words are too large to share.
class _Facts extends StatelessWidget {
  const _Facts(this.stats);

  final List<Stat> stats;

  @override
  Widget build(BuildContext context) => context.cramped
      ? Rows(
          children: [
            for (final s in stats)
              RowTile(
                title: s.label,
                subtitle: s.detail,
                trailing: Text(
                  s.value,
                  style: context.type.number.copyWith(fontSize: 22),
                ),
              ),
          ],
        )
      : StatRow(children: stats);
}

/// Whether they are in school today, which is what a parent opens this for.
class _TodayMark extends StatelessWidget {
  const _TodayMark({
    required this.name,
    required this.mark,
    required this.cameIn,
    required this.joinedAfter,
    required this.left,
    required this.school,
  });

  /// Null when it is about the person reading.
  final String? name;
  final AttendanceMark? mark;

  /// When the front desk saw them come in late.
  final DateTime? cameIn;

  /// Without a mark, whether their class has a register from before they joined
  /// it.
  final bool joinedAfter;

  /// Whether they have gone home since.
  final bool left;
  final bool school;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final who = name == null ? 'You were' : '$name was';
    final (icon, color, text) = switch (mark) {
      _ when !school => (Symbols.weekend_rounded, p.inkSoft, 'No school today'),
      AttendanceMark.present => (
        AttendanceMark.present.icon,
        p.goodText,
        left
            ? '$who in school today'
            : name == null
            ? 'You are in school today'
            : '$name is in school today',
      ),
      AttendanceMark.late => (
        AttendanceMark.late.icon,
        p.warnText,
        [
          '$who late today',
          if (cameIn case final at?) 'in at ${context.fmt.time(at)}',
        ].join(', '),
      ),
      AttendanceMark.absent => (
        AttendanceMark.absent.icon,
        p.badText,
        '$who marked absent today',
      ),
      AttendanceMark.excused => (
        AttendanceMark.excused.icon,
        p.inkSoft,
        name == null
            ? 'You have permission to be away today'
            : '$name has permission to be away today',
      ),
      null => (
        Symbols.pending_actions_rounded,
        p.inkSoft,
        joinedAfter
            ? 'Today\u2019s register was taken before '
                  '${name ?? 'you'} joined the class'
            : 'Today\u2019s register has not been taken yet',
      ),
    };
    return MergeSemantics(
      child: Row(
        children: [
          Icon(icon, color: color, size: 24, fill: 1),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: context.type.row)),
        ],
      ),
    );
  }
}

/// The term as a calendar, each school day wearing its mark, and below it
/// every time they were late or away. Picking one turns the calendar to it.
class _Days extends StatefulWidget {
  const _Days({super.key, required this.student, required this.today});

  final Student student;
  final DateTime today;

  @override
  State<_Days> createState() => _DaysState();
}

class _DaysState extends State<_Days> {
  static const _few = 5;

  final _calendar = GlobalKey();

  /// Null follows today.
  DateTime? _month;
  Spell? _picked;
  bool _all = false;

  void _show(Spell spell) {
    Haptic.tick(context);
    setState(() {
      _picked = _picked == spell ? null : spell;
      _month = DateTime(spell.from.year, spell.from.month);
    });
    Scrollable.ensureVisible(
      _calendar.currentContext!,
      duration: context.motion(Motion.slow),
      curve: Motion.enter,
      alignment: .2,
    );
  }

  @override
  Widget build(BuildContext context) {
    final attendance = context.watch<AttendanceStore>();
    final id = widget.student.id;
    final month = _month ?? DateTime(widget.today.year, widget.today.month);
    final marks = {
      for (
        var d = month;
        d.month == month.month && !d.isAfter(widget.today);
        d = addDays(d, 1)
      )
        d: attendance.markFor(id, d),
    };
    final spells = spellsOf(attendance, id);
    final picked = _picked;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MonthGrid(
          key: _calendar,
          month: month,
          first: attendance.termStart,
          last: widget.today,
          onMonth: (m) => setState(() {
            _month = m;
            _picked = null;
          }),
          day: (context, date) => _MarkedDay(
            date,
            mark: marks[date],
            today: date == widget.today,
            picked:
                picked != null &&
                !date.isBefore(picked.from) &&
                !date.isAfter(picked.to) &&
                marks[date] != null,
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 18,
          runSpacing: 8,
          children: [
            for (final mark in AttendanceMark.values)
              _Key(mark, marks.values.where((m) => m == mark).length),
          ],
        ),
        if (spells.isNotEmpty)
          Section(
            title: 'Late or away this term',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Rows.folding(
                  indent: 38,
                  children: [
                    for (final spell in _all ? spells : spells.take(_few))
                      _SpellRow(
                        spell,
                        key: ValueKey(spell.from),
                        onTap: () => _show(spell),
                      ),
                  ],
                ),
                if (spells.length > _few)
                  AppButton(
                    _all ? 'Show fewer' : 'Show all ${spells.length}',
                    small: true,
                    kind: ButtonKind.plain,
                    onPressed: () => setState(() => _all = !_all),
                  ),
              ],
            ),
          )
        else if (attendance.summary(id).days > 0)
          const Padding(
            padding: EdgeInsets.only(top: 26),
            child: Note(
              'No days missed and never late this term.',
              icon: Symbols.check_circle_rounded,
              tone: Tone.good,
            ),
          ),
      ],
    );
  }
}

class _SpellRow extends StatelessWidget {
  const _SpellRow(this.spell, {super.key, required this.onTap});

  final Spell spell;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final (:mark, :from, :to, :days) = spell;
    return RowTile(
      leading: Icon(
        mark.icon,
        size: 24,
        fill: 1,
        color: mark.inkIn(context.colors),
      ),
      title: days == 1
          ? fmt.weekday(from)
          : '${fmt.shortDate(from)} to ${fmt.shortDate(to)}',
      subtitle: days == 1
          ? mark.label
          : '${mark.label}, ${Fmt.count(days, 'school day')}',
      onTap: onTap,
    );
  }
}

class _MarkedDay extends StatelessWidget {
  const _MarkedDay(
    this.date, {
    required this.mark,
    required this.today,
    required this.picked,
  });

  final DateTime date;
  final AttendanceMark? mark;
  final bool today;

  /// Part of the spell chosen in the list below.
  final bool picked;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final mark = this.mark;
    final quiet = mark == null || mark == AttendanceMark.present;
    return Semantics(
      label: [
        context.fmt.weekday(date),
        if (today) 'today',
        if (mark != null) mark.label,
      ].join(', '),
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Center(
          child: Container(
            width: 42,
            height: 46,
            decoration: BoxDecoration(
              color: switch (mark) {
                null => null,
                AttendanceMark.present => p.tint(p.good, .1),
                AttendanceMark.late => p.tint(p.warn, .3),
                AttendanceMark.absent => p.tint(p.bad, .24),
                AttendanceMark.excused => p.ink.withValues(alpha: .09),
              },
              borderRadius: BorderRadius.circular(13),
              border: today
                  ? Border.all(color: p.sun, width: 2.5)
                  : picked
                  ? Border.all(color: p.ink, width: 2)
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${date.day}',
                  textScaler: TextScaler.noScaling,
                  style: context.type.number.copyWith(
                    fontSize: 14.5,
                    height: 1.15,
                    fontWeight: today || !quiet
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: mark == null && !today ? p.inkFaint : p.ink,
                  ),
                ),
                if (mark != null)
                  Icon(mark.icon, size: 15, fill: 1, color: mark.inkIn(p)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key(this.mark, this.count);

  final AttendanceMark mark;
  final int count;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(mark.icon, size: 18, fill: 1, color: mark.inkIn(context.colors)),
        const SizedBox(width: 5),
        Text('${mark.label} $count', style: context.type.small),
      ],
    ),
  );
}
