import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'looks.dart';
import 'new_poll_page.dart';

/// Who may ask the school something.
bool canAsk(Role role) =>
    const {Role.teacher, Role.admin, Role.frontDesk}.contains(role);

/// Questions for the school to vote on.
class PollsPage extends StatelessWidget {
  const PollsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final community = context.watch<CommunityStore>();
    final me = context.watch<SessionStore>().me;
    // Follow the clock, so a poll closes when it says it does.
    context.select((SchoolClock c) => c.now.minute);
    final polls = community.pollsFor(me.id);
    final open = [
      for (final p in polls)
        if (community.isOpen(p)) p,
    ];
    final closed = [
      for (final p in polls)
        if (!community.isOpen(p)) p,
    ];
    return PageFrame(
      title: 'Polls',
      floating: canAsk(me.role)
          ? FloatingAction(
              'New poll',
              icon: Symbols.add_rounded,
              onTap: () => context.push<void>(const NewPollPage()),
            )
          : null,
      children: [
        if (polls.isEmpty)
          const EmptyState(
            title: 'Nothing to vote on',
            message: 'When the school wants your opinion, it will ask here.',
            moment: 1.25,
          ),
        for (final (i, p) in open.indexed) ...[
          if (i > 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 26),
              child: Divider(color: context.colors.line),
            ),
          Reveal(key: ValueKey(p.id), order: i, child: PollView(p)),
        ],
        if (closed.isNotEmpty)
          Section(
            title: 'Decided',
            top: open.isEmpty ? 0 : 44,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 32,
              children: [for (final p in closed) PollView(p)],
            ),
          ),
        if (canAsk(me.role)) const SizedBox(height: 64),
      ],
    );
  }
}

/// One question. Voting turns the choices into bars that race out to their
/// share.
class PollView extends StatelessWidget {
  const PollView(this.poll, {super.key});

  final Poll poll;

  @override
  Widget build(BuildContext context) {
    final community = context.read<CommunityStore>();
    final me = context.read<SessionStore>().me;
    final type = context.type;
    final open = community.isOpen(poll);
    final mine = poll.votes[me.id];
    final canVote =
        open &&
        context.read<DirectoryStore>().inAudience(me, poll.audience) &&
        poll.authorId != me.id;
    final showing = !canVote || mine != null;
    final total = poll.votes.length;
    final most = [for (var i = 0; i < poll.options.length; i++) poll.count(i)]
        .fold(0, (a, b) => a > b ? a : b);
    final votes = Fmt.count(total, 'vote');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(poll.question, style: open ? type.title : type.heading),
        const SizedBox(height: 4),
        Text(
          open
              ? 'Closes ${context.fmt.dayInline(poll.closesAt)}. '
                    'For ${audienceInline(poll.audience)}.'
              : 'Closed ${context.fmt.dayInline(poll.closesAt)}.',
          style: type.small,
        ),
        const SizedBox(height: 14),
        for (final (i, option) in poll.options.indexed)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
            child: _Option(
              option,
              order: i,
              share: poll.share(i),
              votes: poll.count(i),
              showing: showing,
              mine: mine == i,
              won: !open && total > 0 && poll.count(i) == most,
              onTap: canVote
                  ? () {
                      if (mine == i) return;
                      if (community.vote(poll.id, me.id, i)) {
                        Haptic.success(context);
                      } else {
                        Toast.problem(context, 'This poll has just closed.');
                      }
                    }
                  : null,
            ),
          ),
        const SizedBox(height: 10),
        Text(
          !open
              ? votes
              : mine != null
              ? '$votes. Tap another to change your mind.'
              : canVote
              ? '$votes so far. Vote to see how it is going.'
              : votes,
          style: type.caption,
        ),
        if (open && (poll.authorId == me.id || me.role == Role.admin))
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              'Take the poll back',
              kind: ButtonKind.plain,
              small: true,
              onPressed: () => _takeBack(context),
            ),
          ),
      ],
    );
  }

  Future<void> _takeBack(BuildContext context) async {
    final community = context.read<CommunityStore>();
    final me = context.read<SessionStore>().me.id;
    final author = context.read<DirectoryStore>().find(poll.authorId);
    final others = author != null && author.active && author.id != me
        ? '${author.displayName} and everyone'
        : 'Everyone';
    final votes = poll.votes.length;
    final yes = await confirm(
      context,
      title: 'Take this poll back?',
      message:
          '${votes == 0 ? 'The question goes' : 'The question and its '
                    '${Fmt.count(votes, 'vote')} go'}. '
          '$others who voted or read about it will hear.',
      action: 'Take the poll back',
      danger: true,
    );
    if (!yes || !context.mounted) return;
    Toast.show(context, 'Poll taken back');
    community.takeBackPoll(poll.id, by: me);
  }
}

class _Option extends StatelessWidget {
  const _Option(
    this.text, {
    required this.order,
    required this.share,
    required this.votes,
    required this.showing,
    required this.mine,
    required this.won,
    required this.onTap,
  });

  final String text;
  final int order;
  final double share;
  final int votes;
  final bool showing;
  final bool mine;
  final bool won;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final open = onTap != null;
    final strong = open ? mine : won;
    final percent = Fmt.percent(share);
    return Pressable(
      onTap: onTap,
      selected: onTap == null ? null : mine,
      excludeChildSemantics: true,
      label: [
        text,
        if (showing) '$percent, ${Fmt.count(votes, 'vote')}',
        if (won) 'most votes',
        if (mine && !open) 'your vote',
      ].join(', '),
      dip: .98,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Corners.tile),
        child: ColoredBox(
          color: p.surface,
          child: Stack(
            children: [
              Positioned.fill(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: showing ? share : 0),
                  duration: context.motion(
                    Motion.scene + Motion.stagger * order,
                  ),
                  curve: Interval(order * .05, 1, curve: Motion.enter),
                  builder: (context, value, child) => FractionallySizedBox(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: value,
                    child: child,
                  ),
                  child: ColoredBox(
                    color: p.tint(p.accent, strong ? .34 : .14),
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 54),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          text,
                          style: type.row.copyWith(
                            fontWeight: strong
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                      if (won) ...[
                        const SizedBox(width: 8),
                        Icon(
                          Symbols.trophy_rounded,
                          size: 21,
                          fill: 1,
                          color: p.ink,
                        ),
                      ],
                      if (mine) ...[
                        const SizedBox(width: 8),
                        DrawnTick(size: 22, color: p.ink),
                      ],
                      if (showing) ...[
                        const SizedBox(width: 12),
                        CountUp(
                          share * 100,
                          format: (v) => '${v.round()}%',
                          style: type.number,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
