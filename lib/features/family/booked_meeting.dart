import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'family_bits.dart';

/// A meeting time in a pill. It looks the same where it is picked and where it
/// ends up, so that it can fly from one to the other.
class TimePill extends StatelessWidget {
  const TimePill(this.at, {super.key, this.filled = false});

  final DateTime at;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: filled ? p.accent : p.wash,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        context.fmt.time(at),
        maxLines: 1,
        style: context.type.label.copyWith(
          color: filled ? p.onAccent : p.ink,
          fontSize: 15,
        ),
      ),
    );
  }
}

/// A meeting this parent has booked.
class BookedMeeting extends StatelessWidget {
  const BookedMeeting(
    this.slot, {
    super.key,
    required this.tag,
    required this.arriving,
    required this.onCancel,
  });

  final MeetingSlot slot;

  /// Marks the time, so that a picked time can fly to it.
  final GlobalKey tag;

  /// True while the time is still on its way here.
  final bool arriving;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final directory = context.watch<DirectoryStore>();
    final teacher = directory.nameOf(slot.teacherId);
    final child = directory.find(slot.studentId);
    final cancel = AppButton(
      'Cancel',
      small: true,
      kind: ButtonKind.plain,
      onPressed: onCancel,
    );
    final stacked = context.largeText;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DateLeaf(slot.startsAt, size: 56),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedOpacity(
                  duration: arriving
                      ? Duration.zero
                      : context.motion(Motion.quick),
                  opacity: arriving ? 0 : 1,
                  child: TimePill(slot.startsAt, key: tag),
                ),
                const SizedBox(height: 6),
                Text(teacher, style: type.row),
                Text(
                  [
                    'About ${child?.firstName ?? 'your child'}',
                    if (slot.topic.isNotEmpty) slot.topic,
                  ].join('. '),
                  style: type.small.copyWith(color: p.inkSoft),
                ),
                if (stacked) cancel,
              ],
            ),
          ),
          if (!stacked) ...[const SizedBox(width: 8), cancel],
        ],
      ),
    );
  }
}
