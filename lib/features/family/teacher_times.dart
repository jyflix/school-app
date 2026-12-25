import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'family_bits.dart';

/// One teacher, opening to show the times they still have.
class TeacherTimes extends StatefulWidget {
  const TeacherTimes({
    super.key,
    required this.teacher,
    required this.child,
    required this.role,
    required this.open,
    required this.onToggle,
    required this.onBooked,
  });

  final Staff teacher;
  final Student child;

  /// What they are to this child: "Class teacher, Science".
  final String role;
  final bool open;
  final VoidCallback onToggle;

  /// Called with the slot and where its pill was on screen.
  final void Function(MeetingSlot slot, Rect? from) onBooked;

  @override
  State<TeacherTimes> createState() => _TeacherTimesState();
}

class _TeacherTimesState extends State<TeacherTimes> {
  /// Times are only laid out once someone has asked for them. After that they
  /// stay, so that closing can be seen and a half-typed topic is kept.
  late bool _asked = widget.open;

  @override
  void didUpdateWidget(TeacherTimes old) {
    super.didUpdateWidget(old);
    _asked = _asked || widget.open;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final TeacherTimes(:teacher, :child) = widget;
    final me = context.watch<SessionStore>().me;
    final slots = context.watch<FamilyStore>().slots(teacherId: teacher.id);
    final now = context.fmt.now;
    final open = [
      for (final s in slots)
        if (!s.isBooked && s.startsAt.isAfter(now)) s,
    ];
    final free = open.length;
    final mine = slots
        .where((s) => s.guardianId == me.id && s.studentId == child.id)
        .firstOrNull;
    final state = Text(
      mine != null
          ? 'Booked'
          : free > 0
          ? '$free free'
          : slots.isEmpty
          ? 'No times'
          : 'Full',
      style: type.small.copyWith(
        color: mine != null
            ? p.goodText
            : free > 0
            ? p.ink
            : p.inkFaint,
        fontWeight: FontWeight.w600,
      ),
    );
    final stacked = context.largeText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Pressable(
          onTap: widget.onToggle,
          selected: widget.open,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(
              children: [
                Avatar(teacher),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(teacher.displayName, style: type.row),
                      Text(widget.role, style: type.small),
                      if (stacked) state,
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (!stacked) state,
                AnimatedRotation(
                  turns: widget.open ? .5 : 0,
                  duration: context.motion(Motion.base),
                  curve: Motion.enter,
                  child: Icon(Symbols.expand_more_rounded, color: p.inkFaint),
                ),
              ],
            ),
          ),
        ),
        Unfold(
          open: widget.open,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: !_asked
                ? const SizedBox(width: double.infinity)
                : mine != null
                ? Text(
                    'You meet ${teacher.displayName} about ${child.firstName} '
                    '${context.fmt.dayInline(mine.startsAt)} at '
                    '${context.fmt.time(mine.startsAt)}. Cancel that meeting '
                    'to choose another time.',
                    style: type.small,
                  )
                : _Times(
                    teacher: teacher,
                    child: child,
                    free: open,
                    offered: slots.isNotEmpty,
                    onBooked: widget.onBooked,
                  ),
          ),
        ),
      ],
    );
  }
}

/// Free times by day, then what it is about, then the button that books it.
class _Times extends StatefulWidget {
  const _Times({
    required this.teacher,
    required this.child,
    required this.free,
    required this.offered,
    required this.onBooked,
  });

  final Staff teacher;
  final Student child;
  final List<MeetingSlot> free;

  /// Whether this teacher has any times, free or taken.
  final bool offered;
  final void Function(MeetingSlot slot, Rect? from) onBooked;

  @override
  State<_Times> createState() => _TimesState();
}

class _TimesState extends State<_Times> {
  final _topic = TextEditingController();
  final _pills = <String, GlobalKey>{};
  MeetingSlot? _picked;

  /// Set when booking failed because the time had just gone.
  DateTime? _lost;

  @override
  void dispose() {
    _topic.dispose();
    super.dispose();
  }

  /// Each time keeps its key, so that its place on screen can be asked for.
  GlobalKey _pillOf(MeetingSlot s) => _pills.putIfAbsent(s.id, GlobalKey.new);

  void _book(MeetingSlot slot) {
    final from = rectOf(_pillOf(slot));
    final done = context.read<FamilyStore>().book(
      slot.id,
      guardianId: context.read<SessionStore>().me.id,
      studentId: widget.child.id,
      topic: _topic.text.trim(),
    );
    if (!done) {
      Haptic.warn(context);
      return setState(() {
        _lost = slot.startsAt;
        _picked = null;
      });
    }
    setState(() => _picked = null);
    _topic.clear();
    widget.onBooked(slot, from);
  }

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final fmt = context.fmt;
    final name = widget.teacher.displayName;
    if (widget.free.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.offered
                ? 'Every time $name offered is taken. Send a message to ask '
                      'for another.'
                : '$name has no times to book at the moment. Send a message '
                      'to ask.',
            style: type.small,
          ),
          const SizedBox(height: 12),
          AppButton(
            'Message $name',
            small: true,
            kind: ButtonKind.soft,
            icon: Symbols.chat_bubble_rounded,
            onPressed: () => chatWith(context, widget.teacher.id),
          ),
        ],
      );
    }

    // The other meetings this parent has, which would overlap.
    final me = context.watch<SessionStore>().me;
    final booked = context.watch<FamilyStore>().slots(guardianId: me.id);
    bool busy(MeetingSlot s) => booked.any(s.overlaps);

    // Someone may take the chosen time while a topic is being typed.
    final picked = widget.free.where((s) => s.id == _picked?.id).firstOrNull;
    final lost = picked == null && _picked != null ? _picked!.startsAt : _lost;
    final days = <DateTime, List<MeetingSlot>>{};
    for (final s in widget.free) {
      (days[dayOf(s.startsAt)] ??= []).add(s);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final MapEntry(key: day, value: slots) in days.entries) ...[
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 8),
            child: Text(
              fmt.weekday(day),
              style: type.small.copyWith(
                color: context.colors.ink,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in slots)
                _Time(
                  s,
                  key: _pillOf(s),
                  selected: s.id == picked?.id,
                  onTap: busy(s)
                      ? null
                      : () => setState(() {
                          _picked = s;
                          _lost = null;
                        }),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        if (widget.free.any(busy))
          Text(
            'You have another meeting at the times that are crossed out.',
            style: type.caption,
          ),
        ProblemLine(
          lost == null
              ? null
              : '${fmt.time(lost)} has just gone. Pick another time.',
        ),
        Unfold(
          open: picked != null,
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                KeepWriting(
                  fields: [_topic],
                  child: AppField(
                    controller: _topic,
                    label: 'What would you like to talk about?',
                    hint: 'You can leave this empty',
                    action: TextInputAction.done,
                  ),
                ),
                const SizedBox(height: 14),
                AppButton(
                  picked == null ? 'Book' : 'Book ${fmt.time(picked.startsAt)}',
                  wide: true,
                  onPressed: picked == null ? null : () => _book(picked),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Time extends StatelessWidget {
  const _Time(
    this.slot, {
    super.key,
    required this.selected,
    required this.onTap,
  });

  final MeetingSlot slot;
  final bool selected;

  /// Null when this parent is busy then.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final off = onTap == null;
    return Pressable(
      onTap: onTap,
      selected: selected,
      dip: .94,
      radius: 99,
      child: AnimatedContainer(
        duration: context.motion(Motion.base),
        curve: Motion.enter,
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? p.accent : p.surface,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              context.fmt.time(slot.startsAt),
              style: context.type.label.copyWith(
                fontSize: 15,
                color: selected
                    ? p.onAccent
                    : off
                    ? p.inkFaint
                    : p.ink,
                decoration: off ? TextDecoration.lineThrough : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
