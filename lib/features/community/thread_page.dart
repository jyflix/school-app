import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'chat_page.dart';
import 'composer.dart';

/// One conversation.
class ThreadPage extends StatefulWidget {
  const ThreadPage({super.key, required this.threadId});

  final String threadId;

  @override
  State<ThreadPage> createState() => _ThreadPageState();
}

class _ThreadPageState extends State<ThreadPage> {
  final _scroll = ScrollController();

  /// Messages that were here when the page opened, or have already arrived.
  /// Anything else makes an entrance.
  late final Set<String> _settled;

  /// The first message that was unread when the page opened.
  String? _firstNew;

  @override
  void initState() {
    super.initState();
    final me = context.read<SessionStore>().me.id;
    final thread = context.read<ChatStore>().thread(widget.threadId);
    _settled = {for (final m in thread?.messages ?? const []) m.id};
    final unread = thread?.unreadFor(me) ?? 0;
    if (unread > 0) {
      _firstNew = thread!.messages
          .where((m) => m.senderId != me)
          .toList()
          .reversed
          .elementAtOrNull(unread - 1)
          ?.id;
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _send(String text) {
    context.read<ChatStore>().send(
      widget.threadId,
      context.read<SessionStore>().me.id,
      text,
    );
    setState(() => _firstNew = null);
    if (_scroll.hasClients && _scroll.offset > 0) {
      context.calm
          ? _scroll.jumpTo(0)
          : _scroll.animateTo(0, duration: Motion.slow, curve: Motion.enter);
    }
  }

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatStore>();
    final me = context.watch<SessionStore>().me.id;
    final thread = chat.thread(widget.threadId);
    if (thread == null || !thread.memberIds.contains(me)) {
      return const PageFrame(
        title: 'Chat',
        children: [
          EmptyState(
            title: 'This conversation is not here',
            message: 'It may belong to another account.',
            moment: 1.25,
          ),
        ],
      );
    }
    // Reading happens by looking: anything new is read once it is on screen.
    if (thread.unreadFor(me) > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) chat.markRead(thread.id, me);
      });
    }
    // Someone in it may leave the school.
    context.watch<DirectoryStore>();
    final over = chat.isOver(thread, me);
    final p = context.colors;
    final messages = thread.messages.reversed.toList();
    final last = messages.firstOrNull;
    final title = chat.titleOf(thread, me);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayFor(p.brightness),
      child: Scaffold(
        body: Column(
          children: [
            _Header(thread, title: title, me: me),
            Expanded(
              child: messages.isEmpty
                  ? Center(
                      child: SingleChildScrollView(
                        child: EmptyState(
                          title: over ? 'No messages' : 'Say hello',
                          message: over
                              ? null
                              : 'This is the start of your chat with $title.',
                          compact: true,
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: _scroll,
                      reverse: true,
                      padding: EdgeInsets.symmetric(
                        horizontal: PageFrame.margin(context) - 4,
                        vertical: 14,
                      ),
                      itemCount: messages.length,
                      findChildIndexCallback: (key) {
                        final id = (key as ValueKey<String>).value;
                        final i = messages.indexWhere((m) => m.id == id);
                        return i < 0 ? null : i;
                      },
                      itemBuilder: (context, i) {
                        final m = messages[i];
                        return KeyedSubtree(
                          key: ValueKey(m.id),
                          child: _Entrance(
                            play: !_settled.contains(m.id),
                            fromMe: m.senderId == me,
                            onDone: () => _settled.add(m.id),
                            child: _Message(
                              m,
                              older: messages.elementAtOrNull(i + 1),
                              newer: i == 0 ? null : messages[i - 1],
                              thread: thread,
                              me: me,
                              startsNew: m.id == _firstNew,
                              isLast: i == 0,
                            ),
                          ),
                        );
                      },
                    ),
            ),
            if (over)
              _Over(thread.isGroup ? 'Everyone else' : title)
            else
              Composer(
                about: thread.id,
                hint: 'Message $title',
                quick: last == null || last.senderId == me
                    ? const []
                    : const ['Thank you', 'Got it', 'Can we talk later?'],
                onSend: _send,
              ),
          ],
        ),
      ),
    );
  }
}

/// Where the box for writing would be, once nobody is left to read it.
class _Over extends StatelessWidget {
  const _Over(this.who);

  final String who;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: context.colors.line)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: PageFrame.margin(context),
          vertical: 18,
        ),
        child: Text(
          '$who has left the school, so this chat is closed.',
          textAlign: TextAlign.center,
          style: context.type.small,
        ),
      ),
    ),
  );
}

class _Header extends StatelessWidget {
  const _Header(this.thread, {required this.title, required this.me});

  final ChatThread thread;
  final String title;
  final String me;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final partner = context.read<ChatStore>().partner(thread, me);
    final here = _here(context);
    return Container(
      padding: EdgeInsets.fromLTRB(
        8,
        MediaQuery.paddingOf(context).top + 6,
        8,
        8,
      ),
      decoration: BoxDecoration(
        color: p.canvas,
        border: Border(bottom: BorderSide(color: p.line)),
      ),
      child: Row(
        children: [
          RoundButton(
            icon: Symbols.arrow_back_rounded,
            label: 'Back',
            onTap: () => Navigator.maybePop(context),
          ),
          const SizedBox(width: 2),
          Expanded(
            child: Pressable(
              label: thread.isGroup ? 'Who is in $title' : 'About $title',
              onTap: () => thread.isGroup
                  ? _showMembers(context)
                  : partner == null
                  ? null
                  : context.open(Feature.directory, arg: partner.id),
              excludeChildSemantics: true,
              dip: .98,
              child: Row(
                children: [
                  ThreadMark(thread, me: me, size: 42),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: type.heading,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          partner == null
                              ? Fmt.count(here.length, 'person', 'people')
                              : partner.active
                              ? describe(context, partner)
                              : 'Has left the school',
                          style: type.caption,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The members who are still at the school.
  List<Person> _here(BuildContext context) => [
    for (final id in thread.memberIds)
      if (context.read<DirectoryStore>().find(id) case final p? when p.active)
        p,
  ];

  void _showMembers(BuildContext context) {
    final viewer = context.read<SessionStore>().me;
    showSheet<void>(
      context,
      title: title,
      builder: (sheet) => Rows(
        indent: 58,
        children: [
          for (final person in _here(context))
            PersonTile(
              person,
              subtitle: person.id == me ? 'You' : null,
              onTap: person.id == me || !canFind(viewer, person)
                  ? null
                  : () {
                      Navigator.pop(sheet);
                      context.open(Feature.directory, arg: person.id);
                    },
            ),
        ],
      ),
    );
  }
}

/// Lifts a new message out of the text box and pushes the others up.
class _Entrance extends StatefulWidget {
  const _Entrance({
    required this.play,
    required this.fromMe,
    required this.onDone,
    required this.child,
  });

  final bool play;
  final bool fromMe;
  final VoidCallback onDone;
  final Widget child;

  @override
  State<_Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<_Entrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
    value: widget.play ? 0 : 1,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started || !widget.play) return;
    _started = true;
    if (context.calm) {
      _controller.value = 1;
      widget.onDone();
    } else {
      _controller.forward().whenComplete(widget.onDone);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    child: widget.child,
    builder: (context, child) {
      final t = _controller.value;
      return Align(
        alignment: Alignment.topCenter,
        heightFactor: Motion.enter.transform(t),
        child: Opacity(
          opacity: (t * 3).clamp(0, 1),
          child: Transform.scale(
            scale: .82 + .18 * Motion.pop.transform(t),
            alignment: widget.fromMe
                ? Alignment.bottomRight
                : Alignment.bottomLeft,
            child: child,
          ),
        ),
      );
    },
  );
}

class _Message extends StatelessWidget {
  const _Message(
    this.message, {
    required this.older,
    required this.newer,
    required this.thread,
    required this.me,
    required this.startsNew,
    required this.isLast,
  });

  final ChatMessage message;
  final ChatMessage? older;
  final ChatMessage? newer;
  final ChatThread thread;
  final String me;
  final bool startsNew;
  final bool isLast;

  /// Messages this close together read as one breath.
  static bool _together(ChatMessage? a, ChatMessage? b) =>
      a != null &&
      b != null &&
      a.senderId == b.senderId &&
      a.sentAt.difference(b.sentAt).inMinutes.abs() < 12;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final fmt = context.fmt;
    final directory = context.read<DirectoryStore>();
    final mine = message.senderId == me;
    final newDay = older == null || !sameDay(older!.sentAt, message.sentAt);
    final gap =
        newDay || message.sentAt.difference(older!.sentAt).inMinutes > 45;
    final joinsAbove = !gap && _together(message, older);
    final joinsBelow = _together(newer, message);
    final sender = directory.find(message.senderId);
    final seen =
        mine &&
        isLast &&
        thread.memberIds
            .where((id) => id != me)
            .every(
              (id) => !(thread.readAt[id] ?? DateTime(2000)).isBefore(
                message.sentAt,
              ),
            );
    const round = Radius.circular(20), tight = Radius.circular(6);

    final bubble = Pressable(
      onTap: null,
      onLongPress: () {
        Clipboard.setData(ClipboardData(text: message.text));
        Haptic.tap(context);
        Toast.show(context, 'Message copied');
      },
      excludeChildSemantics: true,
      label:
          '${mine ? 'You' : sender?.displayName ?? 'Someone'}, '
          '${fmt.time(message.sentAt)}: ${message.text}',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
        decoration: BoxDecoration(
          color: mine ? p.accent : p.surface,
          borderRadius: BorderRadius.only(
            topLeft: !mine && joinsAbove ? tight : round,
            topRight: mine && joinsAbove ? tight : round,
            bottomLeft: !mine && joinsBelow ? tight : round,
            bottomRight: mine && joinsBelow ? tight : round,
          ),
        ),
        child: Text(
          message.text,
          style: type.body.copyWith(
            color: mine ? p.onAccent : p.ink,
            height: 1.4,
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (startsNew) const _NewLine(),
        if (gap)
          Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 10),
            child: Text(
              newDay ? fmt.dayTime(message.sentAt) : fmt.time(message.sentAt),
              textAlign: TextAlign.center,
              style: type.caption,
            ),
          ),
        Padding(
          padding: EdgeInsets.only(top: joinsAbove ? 3 : 8),
          child: Row(
            mainAxisAlignment: mine
                ? MainAxisAlignment.end
                : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!mine && thread.isGroup)
                SizedBox(
                  width: 38,
                  child: joinsBelow
                      ? null
                      : Align(
                          alignment: Alignment.centerLeft,
                          child: ExcludeSemantics(
                            child: Avatar(sender, size: 30),
                          ),
                        ),
                ),
              Flexible(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth:
                        MediaQuery.widthOf(context)
                            .clamp(0, Layout.maxWidth)
                            .toDouble() *
                        .76,
                  ),
                  child: Column(
                    crossAxisAlignment: mine
                        ? CrossAxisAlignment.end
                        : CrossAxisAlignment.start,
                    children: [
                      if (!mine && thread.isGroup && !joinsAbove)
                        Padding(
                          padding: const EdgeInsets.only(left: 4, bottom: 3),
                          child: ExcludeSemantics(
                            child: Text(
                              sender?.displayName ?? 'Someone who left',
                              style: type.caption,
                            ),
                          ),
                        ),
                      bubble,
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        if (seen)
          Padding(
            padding: const EdgeInsets.only(top: 4, right: 4),
            child: Text('Seen', textAlign: TextAlign.end, style: type.caption),
          ),
      ],
    );
  }
}

class _NewLine extends StatelessWidget {
  const _NewLine();

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        children: [
          Expanded(child: Divider(color: p.accent)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              'New',
              style: context.type.caption.copyWith(
                color: p.accent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(child: Divider(color: p.accent)),
        ],
      ),
    );
  }
}
