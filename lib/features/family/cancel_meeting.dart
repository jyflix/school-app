import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'family_bits.dart';

/// Opens one booked meeting for its teacher: who, about whom, and a way to
/// write to them or cancel.
Future<void> showMeeting(BuildContext context, MeetingSlot slot) async {
  final fmt = context.fmt;
  // The sheet closes first, so whatever comes next opens on the page itself.
  final next = await showSheet<_Next>(
    context,
    title: '${fmt.time(slot.startsAt)}, ${fmt.weekday(slot.startsAt)}',
    builder: (_) => _MeetingSheet(slot),
  );
  if (next == null || !context.mounted) return;
  if (next.message) return chatWith(context, slot.guardianId!);

  final me = context.read<SessionStore>().me.id;
  final reason = next.reason;
  final parent = context.read<DirectoryStore>().nameOf(slot.guardianId);
  context.read<FamilyStore>().cancelBooking(slot.id, by: me);
  if (reason.isNotEmpty) {
    final chat = context.read<ChatStore>();
    chat.send(
      chat.openWith(me, slot.guardianId!).id,
      me,
      'I have to cancel our meeting on ${fmt.weekday(slot.startsAt)} at '
      '${fmt.time(slot.startsAt)}. $reason',
    );
  }
  Haptic.success(context);
  Toast.show(
    context,
    reason.isEmpty
        ? '$parent has been told'
        : '$parent has been told, with your message',
  );
}

/// What to do after the sheet closes.
typedef _Next = ({bool message, String reason});

class _MeetingSheet extends StatefulWidget {
  const _MeetingSheet(this.slot);

  final MeetingSlot slot;

  @override
  State<_MeetingSheet> createState() => _MeetingSheetState();
}

class _MeetingSheetState extends State<_MeetingSheet> {
  final _reason = TextEditingController();
  bool _cancelling = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _close(_Next next) => Navigator.of(context).pop(next);

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<DirectoryStore>();
    final type = context.type;
    final slot = widget.slot;
    final parent = directory.find(slot.guardianId);
    final child = directory.find(slot.studentId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Rows(
          indent: 58,
          children: [
            if (parent != null) PersonTile(parent),
            if (child != null) PersonTile(child),
          ],
        ),
        if (slot.topic.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Topic: ${slot.topic}', style: type.body),
          ),
        const SizedBox(height: 18),
        Unfold(
          open: !_cancelling,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppButton(
                'Message ${parent?.displayName ?? 'the family'}',
                wide: true,
                kind: ButtonKind.soft,
                icon: Symbols.chat_bubble_rounded,
                onPressed: () => _close((message: true, reason: '')),
              ),
              const SizedBox(height: 8),
              AppButton(
                'Cancel this meeting',
                wide: true,
                kind: ButtonKind.plain,
                onPressed: () => setState(() => _cancelling = true),
              ),
            ],
          ),
        ),
        Unfold(
          open: _cancelling,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              KeepWriting(
                fields: [_reason],
                child: IdeaField(
                  controller: _reason,
                  label: 'Tell them why, if you like',
                  hint: 'Sent to them as a message',
                  lines: 2,
                  ideas: const [
                    'I am away that day.',
                    'Could we find another time?',
                  ],
                  onChanged: () {},
                ),
              ),
              const SizedBox(height: 18),
              AppButton(
                'Cancel the meeting',
                wide: true,
                kind: ButtonKind.danger,
                onPressed: () =>
                    _close((message: false, reason: _reason.text.trim())),
              ),
              const SizedBox(height: 6),
              AppButton(
                'Keep it',
                wide: true,
                kind: ButtonKind.plain,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
