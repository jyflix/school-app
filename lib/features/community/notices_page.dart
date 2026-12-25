import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/close_page.dart';
import '../../app/nav.dart';
import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'looks.dart';
import 'new_notice_page.dart';
import 'pinned_paper.dart';

/// Who may put something on the board.
bool canPost(Role role) => const {
  Role.teacher,
  Role.admin,
  Role.librarian,
  Role.frontDesk,
}.contains(role);

/// The noticeboard: papers pinned to felt, the important ones across the top.
class NoticesPage extends StatefulWidget {
  const NoticesPage({super.key});

  @override
  State<NoticesPage> createState() => _NoticesPageState();
}

class _NoticesPageState extends State<NoticesPage> {
  NoticeTopic? _topic;

  @override
  Widget build(BuildContext context) {
    final community = context.watch<CommunityStore>();
    final me = context.watch<SessionStore>().me;
    final all = community.noticesFor(me.id);
    final topics = {for (final n in all) n.topic};
    final topic = topics.contains(_topic) ? _topic : null;
    final shown = [
      for (final n in all)
        if (topic == null || n.topic == topic) n,
    ];
    final unread = community.unreadNotices(me.id);
    return PageFrame(
      title: 'Noticeboard',
      subtitle: unread == 0 ? 'You have read everything' : '$unread to read',
      floating: canPost(me.role)
          ? FloatingAction(
              'New notice',
              icon: Symbols.add_rounded,
              onTap: () => context.push<void>(const NewNoticePage()),
            )
          : null,
      children: [
        if (topics.length > 1) ...[
          Choices<NoticeTopic?>(
            options: [
              (null, 'All'),
              for (final t in NoticeTopic.values)
                if (topics.contains(t)) (t, t.label),
            ],
            icons: {for (final t in NoticeTopic.values) t: t.icon},
            value: topic,
            onChanged: (t) => setState(() => _topic = t),
          ),
          const SizedBox(height: 14),
        ],
        if (all.isEmpty)
          const EmptyState(
            title: 'The board is empty',
            message: 'News from the school will be pinned here.',
            moment: 1.25,
          )
        else
          AnimatedSwitcher(
            duration: context.motion(Motion.base),
            transitionBuilder: crossFade,
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.topCenter,
              children: [...previous, ?current],
            ),
            child: _Board(shown, key: ValueKey(topic)),
          ),
        // Room for the button that floats over the board.
        if (canPost(me.role)) const SizedBox(height: 64),
      ],
    );
  }
}

class _Board extends StatelessWidget {
  const _Board(this.notices, {super.key});

  final List<Notice> notices;

  @override
  Widget build(BuildContext context) {
    final roomy = MediaQuery.textScalerOf(context).scale(10) <= 13;
    return FeltBoard(
      child: LayoutBuilder(
        builder: (context, box) {
          final columns = !roomy
              ? 1
              : box.maxWidth > 520
              ? 3
              : 2;
          final wide = [
            for (final n in notices)
              if (n.pinned || columns == 1) n,
          ];
          final rest = [
            for (final n in notices)
              if (!n.pinned && columns > 1) n,
          ];
          // Each paper goes under the shortest column, so the board stays even
          // and still reads newest first.
          final stacks = List.generate(columns, (_) => <(int, Notice)>[]);
          final heights = List.filled(columns, 0.0);
          for (final (i, n) in rest.indexed) {
            var c = 0;
            for (var k = 1; k < columns; k++) {
              if (heights[k] < heights[c] - 1) c = k;
            }
            stacks[c].add((i + wide.length, n));
            heights[c] +=
                74 +
                (n.title.length / 15).ceil() * 20 +
                (n.body.length / 19).ceil().clamp(0, 4) * 19;
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              for (final (i, n) in wide.indexed)
                Reveal(
                  key: ValueKey(n.id),
                  order: i,
                  from: const Offset(0, -26),
                  child: _Paper(n, wide: true, tilt: roomy),
                ),
              if (rest.isNotEmpty)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [
                    for (final stack in stacks)
                      Expanded(
                        child: Column(
                          spacing: 14,
                          children: [
                            for (final (i, n) in stack)
                              Reveal(
                                key: ValueKey(n.id),
                                order: i,
                                from: const Offset(0, -26),
                                child: _Paper(n),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Paper extends StatelessWidget {
  const _Paper(this.notice, {this.wide = false, this.tilt = true});

  final Notice notice;
  final bool wide;
  final bool tilt;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final me = context.read<SessionStore>().me.id;
    final directory = context.read<DirectoryStore>();
    final fresh = notice.authorId != me && !notice.readBy.contains(me);
    final urgent = notice.topic == NoticeTopic.urgent;
    final author = directory.find(notice.authorId);
    final when = context.fmt.agoInline(notice.postedAt);
    final tint = urgent ? p.badText : (fresh ? p.accent : p.inkFaint);
    return PinnedPaper(
      fresh: fresh,
      tilt: tilt ? PinnedPaper.tiltFor(notice.id) * (wide ? .4 : 1) : 0,
      onTap: () => context.open(Feature.notices, arg: notice.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(notice.topic.icon, size: 16, fill: 1, color: tint),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  notice.topic.label,
                  style: type.caption.copyWith(color: tint),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            notice.title,
            style: wide
                ? type.heading
                : type.heading.copyWith(fontSize: 16.5, height: 1.2),
          ),
          const SizedBox(height: 5),
          Text(
            notice.body,
            style: wide ? type.small : type.small.copyWith(fontSize: 14),
            maxLines: wide ? 3 : 4,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 9),
          Text(
            '${author?.displayName ?? 'The school'}, $when',
            style: type.caption,
          ),
        ],
      ),
    );
  }
}

/// One notice, taken off the board to read.
class NoticePage extends StatefulWidget {
  const NoticePage({super.key, required this.noticeId});

  final String noticeId;

  @override
  State<NoticePage> createState() => _NoticePageState();
}

class _NoticePageState extends State<NoticePage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<CommunityStore>().readNotice(
        widget.noticeId,
        context.read<SessionStore>().me.id,
      );
    });
  }

  Future<void> _remove(Notice notice) async {
    final community = context.read<CommunityStore>();
    final yes = await confirm(
      context,
      title: 'Take this notice down?',
      message:
          'Nobody will be able to read it any more. '
          '${everyoneWith(context, notice.authorId)} who has read it will '
          'hear that it is gone.',
      action: 'Take it down',
      danger: true,
    );
    if (!yes || !mounted) return;
    final me = context.read<SessionStore>().me.id;
    Toast.show(context, 'Notice taken down', icon: Symbols.delete_rounded);
    await closeThen(context, () => community.removeNotice(notice.id, by: me));
  }

  @override
  Widget build(BuildContext context) {
    final community = context.watch<CommunityStore>();
    final me = context.watch<SessionStore>().me;
    final directory = context.read<DirectoryStore>();
    final notice = community
        .noticesFor(me.id)
        .where((n) => n.id == widget.noticeId)
        .firstOrNull;
    if (notice == null) {
      return PageFrame(
        title: 'Noticeboard',
        children: [
          if (community.notice(widget.noticeId) case final other?)
            notForYou('notice', other.audience)
          else
            const EmptyState(
              title: 'This notice was taken down',
              message: 'The person who wrote it may have posted a newer one.',
              moment: 1.25,
            ),
        ],
      );
    }
    final author = directory.find(notice.authorId);
    final owns = notice.authorId == me.id || me.role == Role.admin;
    final readers = directory
        .reach(notice.audience)
        .where((p) => p.id != notice.authorId)
        .toList();
    final read = readers.where((p) => notice.readBy.contains(p.id)).length;
    return PageFrame(
      title: notice.title,
      subtitle: 'For ${audienceInline(notice.audience)}',
      actions: [
        if (owns)
          RoundButton(
            icon: Symbols.keep_rounded,
            fill: notice.pinned ? 1 : 0,
            label: notice.pinned ? 'Take off the top' : 'Keep at the top',
            onTap: () {
              community.setPinned(notice.id, pinned: !notice.pinned);
              Haptic.tap(context);
              Toast.show(
                context,
                notice.pinned
                    ? 'No longer kept at the top'
                    : 'Kept at the top of the board',
                icon: Symbols.keep_rounded,
              );
            },
          ),
        if (owns)
          RoundButton(
            icon: Symbols.delete_rounded,
            label: 'Take down',
            onTap: () => _remove(notice),
          ),
      ],
      children: [
        FeltBoard(
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 18),
          child: PinnedPaper(
            sway: .02,
            padding: const EdgeInsets.fromLTRB(20, 30, 20, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Tag(
                  notice.topic.label,
                  icon: notice.topic.icon,
                  tone: notice.topic == NoticeTopic.urgent
                      ? Tone.bad
                      : Tone.accent,
                ),
                const SizedBox(height: 14),
                SelectableText(
                  notice.body,
                  style: context.type.body.copyWith(fontSize: 17.5),
                ),
                const SizedBox(height: 18),
                Text(
                  context.fmt.dayTime(notice.postedAt),
                  style: context.type.caption,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (author != null)
          PersonTile(
            author,
            onTap: author.id == me.id || !canFind(me, author)
                ? null
                : () => context.open(Feature.directory, arg: author.id),
          ),
        if (owns && readers.isNotEmpty)
          Section(
            title: 'Read by $read of ${readers.length}',
            top: 18,
            child: ProgressLine(
              read / readers.length,
              label: '$read of ${readers.length} people have read this',
            ),
          ),
      ],
    );
  }
}
