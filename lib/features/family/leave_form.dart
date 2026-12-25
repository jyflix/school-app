import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/child_switch.dart';
import '../../app/nav.dart';
import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'day_range.dart';
import 'family_bits.dart';
import 'leave_letter.dart';
import 'leave_page.dart';
import 'leave_words.dart';

/// Asks for time off: a parent for the child they picked, staff for themselves.
class LeaveForm extends StatefulWidget {
  const LeaveForm({super.key, this.kind, this.day, this.title = _ask});

  /// What to start from, when the page that opened this already knows.
  final LeaveKind? kind;
  final DateTime? day;
  final String title;

  static const _ask = 'Ask for time off';

  @override
  State<LeaveForm> createState() => _LeaveFormState();
}

class _LeaveFormState extends State<LeaveForm> {
  final _reason = TextEditingController();
  final _reasonFocus = FocusNode();
  late LeaveKind? _kind = widget.kind;
  late DayRange _days = _firstChoice();

  /// Set once someone tries to send, so errors do not show too early.
  bool _tried = false;
  int _refused = 0;

  DayRange _firstChoice() {
    final today = context.read<SchoolClock>().today;
    final day =
        widget.day ?? (isSchoolDay(today) ? today : nextSchoolDay(today));
    return (from: day, to: day);
  }

  @override
  void dispose() {
    _reason.dispose();
    _reasonFocus.dispose();
    super.dispose();
  }

  /// The first request that already covers one of the chosen days.
  LeaveRequest? _clash(List<LeaveRequest> asked) => asked
      .where(
        (r) =>
            r.status != LeaveStatus.declined &&
            !r.from.isAfter(_days.to) &&
            !r.until.isBefore(_days.from),
      )
      .firstOrNull;

  void _send(Person who, List<LeaveRequest> asked) {
    final reason = _reason.text.trim();
    if (_kind == null || reason.isEmpty || _clash(asked) != null) {
      Haptic.warn(context);
      setState(() {
        _tried = true;
        _refused++;
      });
      if (_kind != null && reason.isEmpty) _reasonFocus.requestFocus();
      return;
    }
    final leave = context.read<LeaveStore>();
    final me = context.read<SessionStore>().me;
    leave.apply(
      personId: who.id,
      requestedBy: me.id,
      kind: _kind!,
      from: _days.from,
      to: _days.to,
      reason: reason,
    );
    Haptic.success(context);
    // The form turns into the letter it made, so going back leads home.
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => LeaveRequestPage(leave.madeBy(me.id).first.id),
        settings: RouteSettings(name: Feature.leave.name),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final session = context.watch<SessionStore>();
    final directory = context.watch<DirectoryStore>();
    final today = context.select((SchoolClock c) => c.today);
    final me = session.me;
    final child = me is Guardian ? session.focusStudent : null;
    final who = child ?? me;
    final asked = [
      for (final r in context.watch<LeaveStore>().madeBy(me.id))
        if (r.personId == who.id) r,
    ];
    final clash = _clash(asked);
    final approver = context.read<LeaveStore>().approverFor(who);
    final count = schoolDaysIn(_days);
    final past = _days.to.isBefore(today);
    final leads =
        who is Student &&
        approver.id == directory.classById(who.classId).homeroomTeacherId;
    // Leave does not get a child out of the building. A gate pass does.
    final inSchoolNow =
        who is Student &&
        !_days.from.isAfter(today) &&
        !past &&
        context.select(
          (SchoolClock c) => c.minuteOfDay < TimetableStore.dayEnd,
        ) &&
        context
            .watch<AttendanceStore>()
            .daysInSchool(who.id, today, today)
            .isNotEmpty &&
        !context
            .watch<FrontDeskStore>()
            .passes(studentId: who.id)
            .any((p) => p.state != .cancelled && sameDay(p.pickupAt, today));

    return KeepWriting(
      fields: [_reason],
      child: PageFrame(
        title: widget.title,
        bottom: AppButton(
          past
              ? 'Explain ${Fmt.count(count, 'day')}'
              : 'Ask for ${Fmt.count(count, 'day')} off',
          wide: true,
          icon: Symbols.send_rounded,
          onPressed: () => _send(who, asked),
        ),
        children: slideToChild(child, [
          const ChildSwitch(padding: EdgeInsets.only(bottom: 6)),
          Section(
            title: 'What for',
            top: 8,
            child: Shake(
              trigger: _kind == null ? _refused : 0,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Choices(
                    wrap: true,
                    options: [for (final k in LeaveKind.values) (k, k.label)],
                    icons: {for (final k in LeaveKind.values) k: k.icon},
                    value: _kind,
                    onChanged: (k) => setState(() => _kind = k),
                  ),
                  ProblemLine(
                    _tried && _kind == null ? 'Choose what it is for.' : null,
                  ),
                ],
              ),
            ),
          ),
          Section(
            title: 'Which days',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                RangeFigure(_days),
                const SizedBox(height: 14),
                DayRangePicker(
                  value: _days,
                  first: addDays(today, -LeaveStore.daysBack),
                  last: addDays(today, 200),
                  taken: (d) => asked.any(
                    (r) => r.status != LeaveStatus.declined && r.covers(d),
                  ),
                  onChanged: (v) => setState(() => _days = v),
                ),
                const SizedBox(height: 6),
                Shake(
                  trigger: clash == null ? 0 : _refused,
                  child: ProblemLine(
                    clash == null
                        ? null
                        : 'You have already asked for '
                              '${rangeInWords(context, daysOff(clash))}. '
                              'Choose other days, or withdraw that request first.',
                  ),
                ),
                if (clash == null)
                  Text(
                    'Tap the first day, then the last. Weekends do not count.',
                    style: context.type.caption,
                    textAlign: TextAlign.center,
                  ),
              ],
            ),
          ),
          if (inSchoolNow)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Note(
                '${who.firstName} is in school today. To collect them early, make '
                'a gate pass.',
                icon: Feature.gatePass.icon,
                action: 'Make a gate pass',
                onAction: () => context.open(Feature.gatePass),
              ),
            ),
          Section(
            title: 'A few words about why',
            child: AppField(
              controller: _reason,
              focusNode: _reasonFocus,
              lines: 3,
              hint: _hint(_kind),
              error: _tried && _reason.text.trim().isEmpty
                  ? 'Write a few words, so ${approver.displayName} can decide.'
                  : null,
              onChanged: (_) {
                if (_tried) setState(() {});
              },
            ),
          ),
          const SizedBox(height: 18),
          MergeSemantics(
            child: Row(
              children: [
                Avatar(approver, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    approver.id == me.id
                        ? 'This comes to you, because you approve time off for staff.'
                        : 'Goes to ${approver.displayName}, '
                              '${who is Student && leads ? 'the class teacher of ${who.classId}' : describe(context, approver).toLowerCase()}. '
                              'You will hear back here.',
                    style: context.type.small.copyWith(color: p.ink),
                  ),
                ),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  static String _hint(LeaveKind? kind) => switch (kind) {
    LeaveKind.sick => 'Fever since last night',
    LeaveKind.medical => 'Dentist at 10:00',
    LeaveKind.family => 'A wedding out of town',
    LeaveKind.personal => 'Moving house',
    _ => 'What should the school know?',
  };
}
