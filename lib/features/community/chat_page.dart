import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../app/on_time.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'new_chat_page.dart';

/// Every conversation, newest first.
class ChatPage extends StatefulWidget {
  const ChatPage({super.key});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatStore>();
    final me = context.watch<SessionStore>().me;
    final threads = chat.threadsFor(me.id);
    final q = _query.trim().toLowerCase();
    // While searching, each conversation shows the message that matched.
    final found = <(ChatThread, ChatMessage?)>[
      for (final t in threads)
        if (q.isEmpty)
          (t, t.last)
        else if (chat.titleOf(t, me.id).toLowerCase().contains(q))
          (t, t.last)
        else if (t.messages
                .where((m) => m.text.toLowerCase().contains(q))
                .lastOrNull
            case final hit?)
          (t, hit),
    ];
    return PageFrame(
      title: 'Chat',
      pinned: SearchField(
        hint: 'Search messages',
        onChanged: (v) => setState(() => _query = v),
      ),
      floating: FloatingAction(
        'New message',
        icon: Symbols.edit_square_rounded,
        onTap: () => context.push<void>(const NewChatPage()),
      ),
      children: [
        if (threads.isEmpty)
          const EmptyState(
            title: 'No messages yet',
            message: 'Write to a teacher or the school office to start one.',
            moment: 1.25,
          )
        else if (found.isEmpty)
          const EmptyState(
            title: 'No matches',
            message: 'Try another word, or a name.',
            moment: 1.25,
          )
        else
          Rows(
            indent: 68,
            children: [
              for (final (thread, message) in found)
                _ThreadTile(thread, message, key: ValueKey(thread.id)),
            ],
          ),
      ],
    );
  }
}

class _ThreadTile extends StatelessWidget {
  const _ThreadTile(this.thread, this.message, {super.key});

  final ChatThread thread;
  final ChatMessage? message;

  @override
  Widget build(BuildContext context) {
    // For "5 min ago".
    watchMinute(context);
    final p = context.colors;
    final type = context.type;
    final chat = context.read<ChatStore>();
    final me = context.read<SessionStore>().me.id;
    final unread = thread.unreadFor(me);
    final m = message;
    final title = chat.titleOf(thread, me);
    final who = m == null
        ? ''
        : m.senderId == me
        ? 'You: '
        : thread.isGroup
        ? '${context.read<DirectoryStore>().nameOf(m.senderId)}: '
        : '';
    final when = m == null
        ? null
        : Text(context.fmt.ago(m.sentAt), style: type.caption);
    final count = unread > 0 ? CountDot(unread) : null;
    // With large text the time and the count get a line of their own.
    final roomy = context.largeText;
    return Pressable(
      onTap: () => context.open(Feature.chat, arg: thread.id),
      dip: .985,
      label: '$title${unread > 0 ? ', $unread new' : ''}. $who${m?.text ?? ''}',
      excludeChildSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            ThreadMark(thread, me: me),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: type.row.copyWith(
                            fontWeight: unread > 0
                                ? FontWeight.w700
                                : FontWeight.w600,
                          ),
                        ),
                      ),
                      if (!roomy && when != null) ...[
                        const SizedBox(width: 10),
                        when,
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          m == null ? 'No messages yet' : '$who${m.text}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: type.small.copyWith(
                            color: unread > 0 ? p.ink : p.inkSoft,
                            fontWeight: unread > 0
                                ? FontWeight.w500
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                      if (!roomy && count != null) ...[
                        const SizedBox(width: 10),
                        count,
                      ],
                    ],
                  ),
                  if (roomy)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(spacing: 10, children: [?when, ?count]),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The picture for a conversation: one person, or two overlapping for a group.
class ThreadMark extends StatelessWidget {
  const ThreadMark(this.thread, {super.key, required this.me, this.size = 54});

  final ChatThread thread;
  final String me;
  final double size;

  @override
  Widget build(BuildContext context) {
    final directory = context.read<DirectoryStore>();
    if (!thread.isGroup) {
      return Avatar(context.read<ChatStore>().partner(thread, me), size: size);
    }
    final others = [
      for (final id in thread.memberIds)
        if (id != me) directory.find(id),
    ];
    final small = size * .68;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        children: [
          Positioned(
            right: 0,
            top: 0,
            child: Avatar(others.elementAtOrNull(1), size: small),
          ),
          Positioned(
            left: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: context.colors.canvas,
                shape: BoxShape.circle,
              ),
              child: Avatar(others.firstOrNull, size: small),
            ),
          ),
        ],
      ),
    );
  }
}
