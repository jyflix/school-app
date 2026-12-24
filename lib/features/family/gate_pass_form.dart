import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/child_switch.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'family_bits.dart';
import 'keep_writing.dart';
import 'leaving_time.dart';

/// Makes a pass for one child: when they leave, who collects them, and why.
/// Pops with the new pass's id.
class GatePassForm extends StatefulWidget {
  const GatePassForm({super.key});

  @override
  State<GatePassForm> createState() => _GatePassFormState();
}

class _GatePassFormState extends State<GatePassForm> {
  final _name = TextEditingController();
  final _reason = TextEditingController();
  final _nameFocus = FocusNode();
  final _reasonFocus = FocusNode();

  late DateTime _day;
  late int _minute;

  /// Which guardian collects, or null when it is someone else.
  late String? _guardian = context.read<SessionStore>().me.id;
  String? _relation;

  /// Set once someone tries to make the pass, so errors do not show too early.
  bool _tried = false;
  int _refused = 0;

  static const _dayStart = TimetableStore.dayStart;
  static const _dayEnd = TimetableStore.dayEnd;

  @override
  void initState() {
    super.initState();
    final clock = context.read<SchoolClock>();
    _day = _days(clock).first;
    _minute = _suggest(clock, _day);
  }

  @override
  void dispose() {
    _name.dispose();
    _reason.dispose();
    _nameFocus.dispose();
    _reasonFocus.dispose();
    super.dispose();
  }

  /// The next five school days. Today drops out near the last bell.
  static List<DateTime> _days(SchoolClock clock) {
    final today = clock.today;
    final open =
        isSchoolDay(today) && clock.minuteOfDay + LeavingTime.step < _dayEnd;
    final days = [open ? today : nextSchoolDay(today)];
    while (days.length < 5) {
      days.add(nextSchoolDay(days.last));
    }
    return days;
  }

  /// The end of the lesson after this one today; lunch on any other day.
  static int _suggest(SchoolClock clock, DateTime day) {
    if (!sameDay(day, clock.today)) {
      return TimetableStore.bells
          .firstWhere((b) => b.kind == PeriodKind.lunch)
          .start;
    }
    final soon = clock.minuteOfDay + 20;
    return TimetableStore.bells.where((b) => b.end >= soon).firstOrNull?.end ??
        _dayEnd;
  }

  /// The first minute that can still be chosen on [_day].
  static int _earliest(SchoolClock clock, DateTime day) {
    if (!sameDay(day, clock.today)) return _dayStart;
    const step = LeavingTime.step;
    return math.max(_dayStart, (clock.minuteOfDay ~/ step + 1) * step);
  }

  String? _timeProblem(SchoolClock clock) {
    final fmt = context.fmt;
    if (_minute < _dayStart || _minute > _dayEnd) {
      return 'School runs from ${fmt.minute(_dayStart)} to '
          '${fmt.minute(_dayEnd)}. Pick a time in between.';
    }
    if (!atMinute(_day, _minute).isAfter(clock.now)) {
      return 'That time has passed. It is ${fmt.minute(clock.minuteOfDay)} now.';
    }
    return null;
  }

  /// A pass that already covers this child on the chosen day.
  GatePass? _double(FrontDeskStore desk, Student child) => desk
      .passes(studentId: child.id)
      .where((g) => g.state == PassState.active && sameDay(g.pickupAt, _day))
      .firstOrNull;

  void _make(Student child) {
    final clock = context.read<SchoolClock>();
    final desk = context.read<FrontDeskStore>();
    final other = _guardian == null;
    final name = _name.text.trim();
    final reason = _reason.text.trim();
    final badName = other && name.isEmpty;
    if (_timeProblem(clock) != null ||
        _double(desk, child) != null ||
        badName ||
        (other && _relation == null) ||
        reason.isEmpty) {
      Haptic.warn(context);
      setState(() {
        _tried = true;
        _refused++;
      });
      if (badName) {
        _nameFocus.requestFocus();
      } else if (reason.isEmpty) {
        _reasonFocus.requestFocus();
      }
      return;
    }
    final me = context.read<SessionStore>().me;
    final guardian = other
        ? null
        : context.read<DirectoryStore>().guardian(_guardian!);
    final pass = desk.createPass(
      studentId: child.id,
      createdBy: me.id,
      pickupBy: guardian?.name ?? name,
      relation: guardian?.relation ?? _relation!,
      pickupAt: atMinute(_day, _minute),
      reason: reason,
    );
    Haptic.success(context);
    Navigator.of(context).pop(pass.id);
  }

  @override
  Widget build(BuildContext context) {
    final child = context.watch<SessionStore>().focusStudent;
    final clock = context.watch<SchoolClock>();
    final directory = context.watch<DirectoryStore>();
    final double = _double(context.watch<FrontDeskStore>(), child);
    final days = _days(clock);
    final timeProblem = _timeProblem(clock);
    final other = _guardian == null;

    return KeepWriting(
      begun: _name.text.trim().isNotEmpty || _reason.text.trim().isNotEmpty,
      child: PageFrame(
        title: 'New gate pass',
        bottom: AppButton(
          'Make a pass for ${child.firstName}',
          wide: true,
          icon: Symbols.confirmation_number_rounded,
          onPressed: () => _make(child),
        ),
        children: [
          const ChildSwitch(padding: EdgeInsets.only(bottom: 4)),
          Section(
            title: 'When',
            top: 8,
            child: Shake(
              trigger: timeProblem == null && double == null ? 0 : _refused,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DayStrip(
                    days: days,
                    value: _day,
                    onChanged: (d) => setState(() {
                      _day = d;
                      _minute = _suggest(clock, d);
                    }),
                  ),
                  const SizedBox(height: 14),
                  LeavingTime(
                    lessons: context.watch<TimetableStore>().classDay(
                      child.classId,
                      _day,
                    ),
                    value: _minute,
                    earliest: _earliest(clock, _day),
                    onChanged: (m) => setState(() => _minute = m),
                  ),
                  ProblemLine(
                    timeProblem ??
                        (double == null
                            ? null
                            : '${child.firstName} already has a pass for '
                                  '${context.fmt.dayTimeInline(double.pickupAt)}. '
                                  'Cancel that one first to change it.'),
                  ),
                ],
              ),
            ),
          ),
          Section(
            title: 'Who is collecting',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final g in directory.guardiansOf(child.id))
                  _Collector(
                    leading: Avatar(g, size: 40),
                    title: g.name,
                    detail: g.relation,
                    selected: _guardian == g.id,
                    onTap: () => setState(() => _guardian = g.id),
                  ),
                _Collector(
                  leading: const IconMark(
                    Symbols.person_add_rounded,
                    size: 40,
                    quiet: true,
                  ),
                  title: 'Someone else',
                  detail: 'Another adult, by name',
                  selected: other,
                  onTap: () => setState(() => _guardian = null),
                ),
                Unfold(
                  open: other,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppField(
                          controller: _name,
                          focusNode: _nameFocus,
                          label: 'Their full name',
                          hint: 'As it is on their ID',
                          capitalization: TextCapitalization.words,
                          error: _tried && other && _name.text.trim().isEmpty
                              ? 'Write their name, so the front desk can check.'
                              : null,
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: 14),
                        Labelled(
                          'How they know ${child.firstName}',
                          child: Choices(
                            wrap: true,
                            options: [for (final r in _relations) (r, r)],
                            value: _relation,
                            onChanged: (r) => setState(() => _relation = r),
                          ),
                        ),
                        ProblemLine(
                          _tried && other && _relation == null
                              ? 'Choose how they know ${child.firstName}.'
                              : null,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Section(
            title: 'Why',
            child: IdeaField(
              controller: _reason,
              focusNode: _reasonFocus,
              hint: 'A word or two for the class teacher',
              ideas: const [
                'Dentist',
                'Doctor',
                'Not feeling well',
                'Family plans',
              ],
              error: _tried && _reason.text.trim().isEmpty
                  ? 'Say why, so the class teacher knows.'
                  : null,
              onChanged: () => setState(() {}),
            ),
          ),
        ],
      ),
    );
  }

  static const _relations = [
    'Grandparent',
    'Aunt or uncle',
    'Brother or sister',
    'Family friend',
    'Neighbour',
  ];
}

/// Someone who could come to the gate.
class _Collector extends StatelessWidget {
  const _Collector({
    required this.leading,
    required this.title,
    required this.detail,
    required this.selected,
    required this.onTap,
  });

  final Widget leading;
  final String title;
  final String detail;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Pressable(
        onTap: onTap,
        selected: selected,
        child: AnimatedContainer(
          duration: context.motion(Motion.base),
          curve: Motion.enter,
          padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
          decoration: BoxDecoration(
            color: selected ? p.wash : p.surface,
            borderRadius: BorderRadius.circular(Corners.tile),
            border: Border.all(
              color: selected ? p.accent : p.surface,
              width: 2,
            ),
          ),
          child: Row(
            children: [
              leading,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: type.row),
                    Text(detail, style: type.small),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 24,
                child: selected ? DrawnTick(size: 22, color: p.accent) : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
