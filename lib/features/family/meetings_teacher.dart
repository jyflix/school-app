import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'cancel_meeting.dart';
import 'family_bits.dart';
import 'letter_paper.dart';
import 'offer_times.dart';

/// A teacher's sign-up sheets: one per day, with the families on their lines
/// and the lines still free.
class TeacherMeetings extends StatelessWidget {
  const TeacherMeetings({super.key});

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().me;
    final slots = context.watch<FamilyStore>().slots(teacherId: me.id);
    final days = <DateTime, List<MeetingSlot>>{};
    for (final s in slots) {
      (days[dayOf(s.startsAt)] ??= []).add(s);
    }
    final booked = slots.where((s) => s.isBooked).length;
    return PageFrame(
      title: Feature.meetings.title,
      subtitle: slots.isEmpty
          ? null
          : '${Fmt.count(booked, 'family', 'families')} booked, '
                '${Fmt.count(slots.length - booked, 'time')} free',
      bottom: AppButton(
        'Offer times',
        wide: true,
        icon: Symbols.more_time_rounded,
        onPressed: () =>
            context.push(const OfferTimes(), name: Feature.meetings.name),
      ),
      children: [
        if (slots.isEmpty)
          const EmptyState(
            title: 'No times offered',
            message:
                'Offer some times and families can book them. Their names '
                'show up here.',
          )
        else
          FoldingColumn(
            children: [
              for (final MapEntry(key: day, value: list) in days.entries)
                Padding(
                  key: ValueKey(day),
                  padding: const EdgeInsets.only(bottom: 22),
                  child: _Sheet(day, list),
                ),
            ],
          ),
      ],
    );
  }
}

/// One day on paper, ruled like the sheet on a classroom door.
class _Sheet extends StatelessWidget {
  const _Sheet(this.day, this.slots);

  final DateTime day;
  final List<MeetingSlot> slots;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final rule = Color.alphaBlend(p.ink.withValues(alpha: .12), paperOf(p));
    return LetterPaper(
      striped: false,
      padding: const EdgeInsets.fromLTRB(18, 18, 10, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              DateLeaf(day),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  context.fmt.weekday(day),
                  style: type.heading.copyWith(fontSize: 20),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FoldingColumn(
            children: [
              for (final s in slots)
                DecoratedBox(
                  key: ValueKey(s.id),
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: rule, width: 1.2)),
                  ),
                  child: Swap(value: s.guardianId, child: _Line(s)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.slot);

  final MeetingSlot slot;

  void _remove(BuildContext context) {
    final store = context.read<FamilyStore>();
    store.removeSlot(slot.id);
    Haptic.tap(context);
    Toast.show(
      context,
      '${context.fmt.time(slot.startsAt)} taken off the sheet',
      icon: Symbols.event_busy_rounded,
      action: 'Undo',
      onAction: () => store.openSlots(
        slot.teacherId,
        slot.startsAt,
        slot.endsAt,
        minutes: slot.minutes,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final directory = context.watch<DirectoryStore>();
    final stacked = context.largeText;
    final time = Text(
      context.fmt.time(slot.startsAt),
      style: type.number.copyWith(
        color: slot.isBooked ? p.ink : p.inkSoft,
        fontSize: 16,
      ),
    );
    final Widget body;
    if (slot.isBooked) {
      final child = directory.find(slot.studentId);
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Families write their own names on the sheet.
          Text(
            directory.nameOf(slot.guardianId),
            style: type.pen.copyWith(color: p.ink, height: 1.1),
          ),
          Text(
            [
              if (child is Student)
                'About ${child.firstName}, ${child.classId}'
              else
                'About ${directory.nameOf(slot.studentId)}',
              if (slot.topic.isNotEmpty) slot.topic,
            ].join('. '),
            style: type.small,
          ),
        ],
      );
    } else {
      body = Text('Free', style: type.body.copyWith(color: p.inkFaint));
    }
    final line = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 46),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: slot.isBooked ? 9 : 0),
        child: Row(
          children: [
            Expanded(
              child: stacked
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [time, body],
                    )
                  : Row(
                      children: [
                        SizedBox(width: 82, child: time),
                        Expanded(child: body),
                      ],
                    ),
            ),
            if (slot.isBooked)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Icon(
                  Symbols.chevron_right_rounded,
                  size: 22,
                  color: p.inkFaint,
                ),
              )
            else
              RoundButton(
                icon: Symbols.close_rounded,
                label: 'Take ${context.fmt.time(slot.startsAt)} off the sheet',
                iconSize: 20,
                color: p.inkSoft,
                onTap: () => _remove(context),
              ),
          ],
        ),
      ),
    );
    if (!slot.isBooked) return line;
    return Pressable(
      onTap: () => showMeeting(context, slot),
      dip: .985,
      child: line,
    );
  }
}
