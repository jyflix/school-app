import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/child_switch.dart';
import '../../app/nav.dart';
import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'club_patch.dart';
import 'clubs_page.dart' show nextMeeting, weekdays;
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
    final lead = directory.find(club.leadId);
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
      children: [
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
        if (lead != null)
          Section(
            title: 'Run by',
            child: PersonTile(
              lead,
              onTap: lead.id == me.id
                  ? null
                  : () => context.open(Feature.directory, arg: lead.id),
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
      ],
    );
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
