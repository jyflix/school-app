import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/child_switch.dart';
import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'club_patch.dart';
import 'new_club_page.dart';
export 'club_page.dart';

const weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday'];

/// Who may start a club and run it.
bool runsClubs(Role role) => role == Role.teacher || role == Role.admin;

/// Every club, by day, with the ones you are in sewn onto your sash.
class ClubsPage extends StatelessWidget {
  const ClubsPage({super.key});

  @override
  Widget build(BuildContext context) {
    // A club changes when someone in it leaves the school.
    context.watch<DirectoryStore>();
    final community = context.watch<CommunityStore>();
    final session = context.watch<SessionStore>();
    final me = session.me;
    final family = me is Student || me is Guardian;
    final student = family ? session.focusStudent : null;
    final mine = student != null
        ? community.clubsOf(student.id)
        : [
            for (final c in community.clubs)
              if (c.leadId == me.id) c,
          ];
    final leaderless = [
      if (me.role == Role.admin)
        for (final c in community.clubs)
          if (community.leaderOf(c) == null) c,
    ];
    final runs = runsClubs(me.role);
    void open(Club c) => context.open(Feature.clubs, arg: c.id);
    return PageFrame(
      title: 'Clubs',
      floating: runs
          ? FloatingAction(
              'Start a club',
              icon: Symbols.add_rounded,
              onTap: () => context.push<void>(const NewClubPage()),
            )
          : null,
      children: slideToChild(student, [
        const ChildSwitch(),
        if (leaderless.isNotEmpty)
          Section(
            title: 'Without a leader',
            top: 4,
            child: Rows(
              indent: 70,
              children: [for (final c in leaderless) _ClubRow(c, onTap: open)],
            ),
          ),
        if (student != null) ...[
          PatchSash(mine, onTap: open),
          const SizedBox(height: 10),
          Text(
            mine.isEmpty
                ? me is Student
                      ? 'Join a club and its patch goes on here.'
                      : 'Sign ${student.firstName} up and the patch goes on '
                            'here.'
                : _nextMeeting(context, mine),
            textAlign: TextAlign.center,
            style: context.type.small,
          ),
        ] else if (mine.isNotEmpty)
          Section(
            title: 'You run',
            top: leaderless.isEmpty ? 4 : 28,
            child: Rows(
              indent: 70,
              children: [for (final c in mine) _ClubRow(c, onTap: open)],
            ),
          ),
        for (var day = DateTime.monday; day <= DateTime.friday; day++)
          if ([
                for (final c in community.clubs)
                  if (c.weekday == day) c,
              ]..sort((a, b) => a.time - b.time)
              case final clubs when clubs.isNotEmpty)
            Section(
              title: '${weekdays[day - 1]}s',
              child: Rows(
                indent: 70,
                children: [
                  for (final c in clubs)
                    _ClubRow(
                      c,
                      joined:
                          student != null && c.memberIds.contains(student.id),
                      onTap: open,
                    ),
                ],
              ),
            ),
        if (runs) const SizedBox(height: 64),
      ]),
    );
  }

  static String _nextMeeting(BuildContext context, List<Club> clubs) {
    final now = context.fmt.now;
    ({Club club, DateTime at})? next;
    for (final c in clubs) {
      final at = nextMeeting(c, now);
      if (next == null || at.isBefore(next.at)) next = (club: c, at: at);
    }
    return 'Next: ${next!.club.name}, '
        '${context.fmt.dayInline(next.at)} at ${context.fmt.time(next.at)}';
  }
}

/// When a club meets next.
DateTime nextMeeting(Club club, DateTime now) {
  var day = dayOf(now);
  while (day.weekday != club.weekday ||
      !day.add(Duration(minutes: club.time)).isAfter(now)) {
    day = addDays(day, 1);
  }
  return DateTime(day.year, day.month, day.day, 0, club.time);
}

class _ClubRow extends StatelessWidget {
  const _ClubRow(this.club, {required this.onTap, this.joined = false});

  final Club club;
  final ValueChanged<Club> onTap;
  final bool joined;

  @override
  Widget build(BuildContext context) {
    final left = club.capacity - club.memberIds.length;
    return RowTile(
      leading: ClubPatch(ClubLook.of(club), sewn: joined, size: 56),
      title: club.name,
      subtitle: '${context.fmt.minute(club.time)}, ${club.place}',
      trailing: joined
          ? const Tag('Joined', icon: Symbols.check_rounded, tone: Tone.accent)
          : left <= 0
          ? const Tag('Full')
          : left <= 3
          ? Tag('$left left', tone: Tone.warn)
          : null,
      onTap: () => onTap(club),
    );
  }
}
