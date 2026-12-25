import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/contact.dart';
import '../../app/nav.dart';
import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';

/// Someone at the school: how to reach them, and where they are.
class PersonPage extends StatelessWidget {
  const PersonPage({super.key, required this.personId});

  final String personId;

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<DirectoryStore>();
    final me = context.watch<SessionStore>().me;
    final person = directory.find(personId);
    if (person == null || (person.id != me.id && !canFind(me, person))) {
      return const PageFrame(
        title: 'Who is who',
        children: [
          EmptyState(
            title: 'Nobody to show',
            message: 'They may have left, or they are not in your classes.',
            moment: 1.25,
          ),
        ],
      );
    }
    Widget portrait({bool live = false}) => Center(
      child: Reveal(
        scale: .7,
        from: Offset.zero,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Avatar(person, size: 132, live: live),
        ),
      ),
    );
    if (!person.active) {
      return PageFrame(
        title: person.displayName,
        children: [
          portrait(),
          const SizedBox(height: 18),
          Text(
            '${person.displayName} has left the school.',
            textAlign: TextAlign.center,
            style: context.type.body,
          ),
        ],
      );
    }
    final self = person.id == me.id;
    final (where, live) = _whereabouts(context, person, me);
    return PageFrame(
      title: person.displayName,
      subtitle: describe(context, person),
      children: [
        portrait(live: live),
        const SizedBox(height: 18),
        if (!self) _Reach(person, me: me),
        if (where != null) ...[
          const SizedBox(height: 22),
          Panel(
            child: Row(
              children: [
                if (live)
                  const LiveDot(size: 11)
                else
                  Icon(
                    Symbols.schedule_rounded,
                    size: 20,
                    color: context.colors.inkFaint,
                  ),
                const SizedBox(width: 12),
                Expanded(child: Text(where, style: context.type.body)),
              ],
            ),
          ),
        ],
        ...switch (person) {
          Staff s => [
            Section(
              title: 'At school',
              child: Facts([
                ('Job', s.title),
                if (s.subjectIds.isNotEmpty)
                  (
                    'Teaches',
                    Fmt.list([
                      for (final id in s.subjectIds)
                        DirectoryStore.subject(id).name,
                    ]),
                  ),
                if (directory.homeroomsOf(s.id) case final own
                    when own.isNotEmpty)
                  (
                    'Class teacher of',
                    Fmt.list([for (final c in own) c.label]),
                  ),
                ('Here since', '${s.joined.year}'),
              ]),
            ),
          ],
          Student s => [
            if (me is Staff) ...[
              Section(
                title: 'Family',
                child: Rows(
                  indent: 58,
                  children: [
                    for (final g in directory.guardiansOf(s.id))
                      PersonTile(
                        g,
                        subtitle: g.relation,
                        onTap: () => context.open(Feature.directory, arg: g.id),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              AppButton(
                'Open full profile',
                icon: Feature.studentProfile.icon,
                kind: ButtonKind.soft,
                wide: true,
                onPressed: () =>
                    context.open(Feature.studentProfile, arg: s.id),
              ),
            ],
          ],
          Guardian g => [
            if (me is Staff)
              Section(
                title: 'Children',
                child: Rows(
                  indent: 58,
                  children: [
                    for (final c in directory.childrenOf(g.id))
                      PersonTile(
                        c,
                        onTap: () =>
                            context.open(Feature.studentProfile, arg: c.id),
                      ),
                  ],
                ),
              ),
          ],
        },
      ],
    );
  }

  /// Where someone is now, in words, and whether they are in a lesson.
  static (String?, bool) _whereabouts(
    BuildContext context,
    Person person,
    Person me,
  ) {
    // Follow the clock, so this changes with the bell.
    context.select((SchoolClock c) => c.now.minute);
    final timetable = context.watch<TimetableStore>();
    final fmt = context.fmt;
    final directory = context.read<DirectoryStore>();
    String until(DayLesson l) => 'until ${fmt.bell(l.period.end)}';
    switch (person) {
      case Staff s when s.role == Role.teacher:
        if (context
            .watch<LeaveStore>()
            .staffAway(fmt.now)
            .any((p) => p.id == s.id)) {
          return ('Away today', false);
        }
        if (timetable.currentForTeacher(s.id) case final now?) {
          return (
            'Teaching ${directory.classById(now.lesson.classId).label} in '
                '${now.lesson.room} ${until(now)}',
            true,
          );
        }
        if (timetable.nextForTeacher(s.id) case final next?) {
          return ('Free until ${fmt.bell(next.period.start)}', false);
        }
        return (null, false);
      case Student s:
        if (_notInLesson(context, s) case final String reason) {
          // Classmates are not told who is ill or away.
          final told =
              me is Staff || me.id == s.id || s.guardianIds.contains(me.id);
          return (told ? reason : null, false);
        }
        if (timetable.currentForClass(s.classId) case final now?) {
          return (
            '${DirectoryStore.subject(now.lesson.subjectId).name} in '
                '${now.lesson.room} ${until(now)}',
            true,
          );
        }
        return (null, false);
      default:
        return (null, false);
    }
  }
}

/// Why a student is not where the timetable says today, or null when they are.
String? _notInLesson(BuildContext context, Student s) {
  final fmt = context.fmt;
  final desk = context.watch<FrontDeskStore>();
  final used = desk
      .passes(studentId: s.id)
      .map((p) => p.usedAt)
      .where((at) => at != null && sameDay(at, fmt.now))
      .firstOrNull;
  if (used != null) return 'Left at ${fmt.time(used)}';
  final visit = desk
      .healthVisits(studentId: s.id)
      .where((v) => sameDay(v.at, fmt.now))
      .firstOrNull;
  switch (visit?.outcome) {
    case CareOutcome.sentHome:
      return 'Sent home';
    case CareOutcome.resting:
      return 'In the sick bay';
    case CareOutcome.backToClass || null:
  }
  final attendance = context.watch<AttendanceStore>();
  final mark = attendance.markFor(s.id, fmt.now);
  if (mark == AttendanceMark.absent) return 'Absent today';
  if (mark == AttendanceMark.excused ||
      mark == null && attendance.isExcused(s.id, fmt.now)) {
    return 'Away today';
  }
  return null;
}

/// Message, call and email, as far as this person may use them.
class _Reach extends StatelessWidget {
  const _Reach(this.person, {required this.me});

  final Person person;
  final Person me;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    spacing: 26,
    children: [
      _way(context, Symbols.forum_rounded, 'Message', () {
        final chat = context.read<ChatStore>().openWith(me.id, person.id);
        context.open(Feature.chat, arg: chat.id);
      }),
      if (canCall(me, person))
        _way(
          context,
          Symbols.call_rounded,
          'Call',
          () => callNumber(context, person.phone),
        ),
      if (person is! Student || me is Staff)
        _way(
          context,
          Symbols.mail_rounded,
          'Email',
          () => sendEmail(context, person.email),
        ),
    ],
  );

  Widget _way(
    BuildContext context,
    IconData icon,
    String label,
    VoidCallback onTap,
  ) => Pressable(
    onTap: onTap,
    label: '$label ${person.displayName}',
    excludeChildSemantics: true,
    radius: 32,
    child: Column(
      children: [
        Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            color: context.colors.wash,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, fill: 1, color: context.colors.accent, size: 27),
        ),
        const SizedBox(height: 7),
        Text(label, style: context.type.label.copyWith(fontSize: 14.5)),
      ],
    ),
  );
}
