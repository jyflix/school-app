import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/child_switch.dart';
import '../../app/nav.dart';
import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'booked_meeting.dart';
import 'family_bits.dart';
import 'teacher_times.dart';

/// Meetings a parent has booked, and their child's teachers to book more with.
class ParentMeetings extends StatefulWidget {
  const ParentMeetings({super.key});

  @override
  State<ParentMeetings> createState() => _ParentMeetingsState();
}

class _ParentMeetingsState extends State<ParentMeetings> {
  final _scroll = ScrollController();
  final _tags = <String, GlobalKey>{};

  /// The teacher whose times are open.
  String? _open;

  /// A meeting whose time is still flying up to it.
  String? _landing;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  GlobalKey _tagOf(String slotId) => _tags.putIfAbsent(slotId, GlobalKey.new);

  /// Sends the chosen time from its pill up to its place in the list, while the
  /// page scrolls there too.
  Future<void> _booked(MeetingSlot slot, Rect? from) async {
    setState(() {
      _open = null;
      _landing = context.calm || from == null ? null : slot.id;
    });
    // The new row has to be laid out before anything can fly to it.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final to = rectOf(_tagOf(slot.id));
    if (_landing == null || from == null || to == null) {
      if (_scroll.hasClients) _scroll.jumpTo(0);
      return setState(() => _landing = null);
    }
    const flight = Duration(milliseconds: 820);
    final up = _scroll.offset;
    if (up > 0) {
      unawaited(_scroll.animateTo(0, duration: flight, curve: Motion.move));
    }
    await flyTo(
      context,
      from: from,
      to: to.translate(0, up),
      duration: flight,
      lift: 46,
      // Flying things leave the page, and its text style with it.
      child: Material(
        type: MaterialType.transparency,
        child: TimePill(slot.startsAt, filled: true),
      ),
    );
    if (!mounted) return;
    Haptic.success(context);
    setState(() => _landing = null);
  }

  Future<void> _cancel(MeetingSlot slot) async {
    final teacher = context.read<DirectoryStore>().nameOf(slot.teacherId);
    final sure = await confirm(
      context,
      title: 'Cancel this meeting?',
      message:
          '$teacher will be told, and the time goes back to other '
          'families.',
      action: 'Cancel meeting',
      cancel: 'Keep it',
      danger: true,
    );
    if (!sure || !mounted) return;
    context.read<FamilyStore>().cancelBooking(
      slot.id,
      by: context.read<SessionStore>().me.id,
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionStore>();
    final directory = context.watch<DirectoryStore>();
    final booked = context.watch<FamilyStore>().slots(
      guardianId: session.me.id,
    );
    final child = session.focusStudent;
    // Nobody, while the principal stands in: she has no times to give.
    final lead = classTeacher(directory, directory.classById(child.classId));
    final teachers = <String, List<String>>{?lead?.id: []};
    for (final t in context.watch<TimetableStore>().teachersOf(child.classId)) {
      (teachers[t.teacherId] ??= []).add(
        DirectoryStore.subject(t.subjectId).name,
      );
    }

    return PageFrame(
      title: Feature.meetings.title,
      controller: _scroll,
      children: [
        Section(
          title: 'Your meetings',
          top: 6,
          child: Resize(
            duration: Motion.slow,
            child: booked.isEmpty
                ? Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      'None booked. Choose a teacher below to pick a time.',
                      style: context.type.body.copyWith(
                        color: context.colors.inkSoft,
                      ),
                    ),
                  )
                : Rows(
                    indent: 70,
                    children: [
                      for (final s in booked)
                        BookedMeeting(
                          s,
                          key: ValueKey(s.id),
                          tag: _tagOf(s.id),
                          arriving: s.id == _landing,
                          onCancel: () => _cancel(s),
                        ),
                    ],
                  ),
          ),
        ),
        Section(
          title: 'Book a time',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const ChildSwitch(padding: EdgeInsets.only(top: 2, bottom: 8)),
              SlideOnChange(
                value: child.id,
                child: Rows(
                  indent: 58,
                  children: [
                    for (final MapEntry(key: id, value: subjects)
                        in teachers.entries)
                      if (directory.find(id) case final Staff teacher)
                        TeacherTimes(
                          key: ValueKey((child.id, id)),
                          teacher: teacher,
                          child: child,
                          role: [
                            if (id == lead?.id) 'Class teacher',
                            ...subjects,
                          ].join(', '),
                          open: _open == id,
                          onToggle: () =>
                              setState(() => _open = _open == id ? null : id),
                          onBooked: _booked,
                        ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
