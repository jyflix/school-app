import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/child_switch.dart';
import '../../app/close_page.dart';
import '../../app/nav.dart';
import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'club_patch.dart';
import 'clubs_page.dart' show nextMeeting, runsClubs, weekdays;
import 'looks.dart';
import 'one_step.dart';

/// One club: what it is, when it meets, and a way in.
class ClubPage extends StatelessWidget {
  const ClubPage({super.key, required this.clubId});

  final String clubId;

  @override
  Widget build(BuildContext context) {
    final community = context.watch<CommunityStore>();
    final session = context.watch<SessionStore>();
    final directory = context.watch<DirectoryStore>();
    final club = community.clubs.where((c) => c.id == clubId).firstOrNull;
    if (club == null) {
      return const PageFrame(
        title: 'Clubs',
        children: [EmptyState(title: 'This club is not running', moment: 1.25)],
      );
    }
    final me = session.me;
    final family = me is Student || me is Guardian;
    final student = family ? session.focusStudent : null;
    final joined = student != null && club.memberIds.contains(student.id);
    final lead = community.leaderOf(club);
    final principal = me.role == Role.admin;
    final fmt = context.fmt;
    final members = [for (final id in club.memberIds) ?directory.find(id)]
      ..sort((a, b) => a.name.compareTo(b.name));
    // Students and parents see who they know; staff see everyone.
    final known = [
      for (final p in members)
        if (p.id != me.id && canFind(me, p)) p,
    ];
    final taken = club.memberIds.length;
    return PageFrame(
      title: club.name,
      subtitle:
          '${weekdays[club.weekday - 1]}s at ${fmt.minute(club.time)}, '
          '${club.place}',
      bottom: student == null
          ? null
          : OneStep(
              value: joined,
              child: _JoinButton(club, student: student, joined: joined),
            ),
      children: slideToChild(student, [
        const ChildSwitch(),
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Reveal(
              scale: .8,
              child: ClubPatch(
                ClubLook.of(club),
                sewn: joined || student == null,
                size: 168,
                animate: true,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          club.about,
          textAlign: TextAlign.center,
          style: context.type.body.copyWith(fontSize: 17.5),
        ),
        Section(
          title: 'Next time',
          child: Text(
            fmt.dayTime(nextMeeting(club, fmt.now)),
            style: context.type.body,
          ),
        ),
        Section(
          title: 'Places',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ProgressLine(
                (taken / club.capacity).clamp(0, 1),
                label: '$taken of ${club.capacity} places taken',
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      club.isFull
                          ? 'Full, with $taken members'
                          : '$taken of ${club.capacity} taken',
                      style: context.type.small,
                    ),
                  ),
                  if (known.isNotEmpty && family) AvatarStack(known),
                ],
              ),
            ],
          ),
        ),
        Section(
          title: lead == null ? 'Needs someone to run it' : 'Run by',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (lead == null)
                Text(
                  '${directory.nameOf(club.leadId)} has left the school.',
                  style: context.type.body,
                )
              else
                PersonTile(
                  lead,
                  onTap: lead.id == me.id
                      ? null
                      : () => context.open(Feature.directory, arg: lead.id),
                ),
              if (principal) ...[
                SizedBox(height: lead == null ? 14 : 4),
                AppButton(
                  lead == null ? 'Choose someone' : 'Choose someone else',
                  kind: lead == null ? ButtonKind.soft : ButtonKind.plain,
                  small: lead != null,
                  onPressed: () => _choose(context, club),
                ),
              ],
            ],
          ),
        ),
        if (!family)
          Section(
            title: Fmt.count(taken, 'member'),
            child: members.isEmpty
                ? Text(
                    'Nobody has joined yet. New members will show up here.',
                    style: context.type.small,
                  )
                : Rows(
                    indent: 58,
                    children: [
                      for (final p in members)
                        PersonTile(
                          p,
                          onTap: () =>
                              context.open(Feature.studentProfile, arg: p.id),
                        ),
                    ],
                  ),
          ),
        if (principal || lead?.id == me.id) ...[
          const SizedBox(height: 24),
          AppButton(
            'Close the club',
            wide: true,
            kind: ButtonKind.plain,
            onPressed: () => _close(context, club, lead: lead),
          ),
        ],
      ]),
    );
  }

  Future<void> _choose(BuildContext context, Club club) async {
    final person = await pickPerson(
      context,
      title: 'Who runs ${club.name}?',
      from: [
        for (final s in byLastName(context.read<DirectoryStore>().staffMembers))
          if (runsClubs(s.role) && s.id != club.leadId) s,
      ],
    );
    if (person == null || !context.mounted) return;
    final community = context.read<CommunityStore>();
    final me = context.read<SessionStore>().me.id;
    community.giveClub(club.id, person.id, by: me);
    Haptic.success(context);
    Toast.show(
      context,
      '${person.id == me ? 'You run' : '${person.displayName} runs'} '
      '${club.name}',
      action: 'Undo',
      onAction: () => community.giveClub(club.id, club.leadId, by: me),
    );
  }

  Future<void> _close(BuildContext context, Club club, {Person? lead}) async {
    final me = context.read<SessionStore>().me.id;
    final members = club.memberIds.length;
    final told = [
      if (lead != null && lead.id != me) lead.displayName,
      if (members > 0) ...[Fmt.count(members, 'member'), 'their parents'],
    ];
    final yes = await confirm(
      context,
      title: 'Close ${club.name}?',
      message: [
        'It comes off the list of clubs.',
        if (told.isNotEmpty) '${Fmt.list(told)} will hear.',
      ].join(' '),
      action: 'Close the club',
      danger: true,
    );
    if (!yes || !context.mounted) return;
    final community = context.read<CommunityStore>();
    Toast.show(context, '${club.name} has closed');
    await closeThen(context, () => community.closeClub(club.id, by: me));
  }
}

/// `today at 2:50 pm`, `on Thursday at 1:10 pm`.
String _when(BuildContext context, Club club) {
  final fmt = context.fmt;
  final next = nextMeeting(club, fmt.now);
  final near = daysBetween(fmt.now, next) < 2;
  return '${near ? '' : 'on '}${fmt.dayInline(next)} at ${fmt.time(next)}';
}

class _JoinButton extends StatelessWidget {
  const _JoinButton(this.club, {required this.student, required this.joined});

  final Club club;
  final Student student;
  final bool joined;

  @override
  Widget build(BuildContext context) {
    final community = context.read<CommunityStore>();
    final me = context.read<SessionStore>().me;
    final myself = me.id == student.id;
    final name = student.firstName;
    if (joined) {
      return AppButton(
        myself ? 'Leave the club' : 'Take $name out',
        wide: true,
        kind: ButtonKind.soft,
        onPressed: () async {
          final yes = await confirm(
            context,
            title: myself ? 'Leave ${club.name}?' : 'Take $name out?',
            message: club.isFull
                ? 'The club is full, so someone else may take the place.'
                : 'You can join again while there are places.',
            action: myself ? 'Leave' : 'Take out',
            danger: true,
          );
          if (yes) community.toggleClub(club.id, student.id, by: me.id);
        },
      );
    }
    return AppButton(
      club.isFull
          ? 'This club is full'
          : myself
          ? 'Join the club'
          : 'Sign $name up',
      wide: true,
      onPressed: club.isFull
          ? null
          : () {
              if (community.toggleClub(club.id, student.id, by: me.id)) {
                Haptic.success(context);
                Toast.show(
                  context,
                  myself
                      ? 'You are in. See you ${_when(context, club)}.'
                      : '$name is in.',
                );
              }
            },
    );
  }
}
