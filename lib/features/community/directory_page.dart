import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'looks.dart';
export 'person_page.dart';

enum _Group { mine, staff, students, parents }

/// Who works and studies here, and where the teachers are right now.
class DirectoryPage extends StatefulWidget {
  const DirectoryPage({super.key});

  @override
  State<DirectoryPage> createState() => _DirectoryPageState();
}

class _DirectoryPageState extends State<DirectoryPage> {
  String _query = '';
  _Group? _picked;

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<DirectoryStore>();
    final timetable = context.watch<TimetableStore>();
    final session = context.watch<SessionStore>();
    // Read the clock so the dots move when the bell goes.
    context.select((SchoolClock c) => c.now.minute);
    final me = session.me;
    final groups = switch (me) {
      Student() => const [
        (_Group.mine, 'My teachers'),
        (_Group.staff, 'All staff'),
        (_Group.students, 'My class'),
      ],
      Guardian() => [
        (_Group.mine, '${session.focusStudent.firstName}\u2019s teachers'),
        (_Group.staff, 'All staff'),
      ],
      Staff() => const [
        (_Group.staff, 'Staff'),
        (_Group.students, 'Students'),
        (_Group.parents, 'Parents'),
      ],
    };
    final group = _picked ?? groups.first.$1;
    final q = _query.trim();
    final people = q.isNotEmpty
        ? [
            for (final p in directory.search(q))
              if (canFind(me, p)) (p, null),
          ]
        : switch (group) {
            _Group.mine => _teachers(
              directory,
              timetable,
              session.focusStudent,
            ),
            // By last name, which is how staff are written.
            _Group.staff => [
              for (final p in byLastName(directory.staffMembers)) (p, null),
            ],
            _Group.students => _sorted(
              me is Student
                  ? directory.studentsIn(me.classId)
                  : directory.students,
            ),
            _Group.parents => _sorted(directory.guardians),
          };
    final away = {
      for (final p in context.watch<LeaveStore>().staffAway(context.fmt.now))
        p.id,
    };
    final shown = [
      for (final p in people)
        if (p.$1.id != me.id) p,
    ];
    return PageFrame(
      title: 'Who is who',
      pinned: SearchField(
        hint: 'Search by name',
        onChanged: (v) => setState(() => _query = v),
      ),
      slivers: [
        FreshSliver(
          value: group,
          sliver: PageFrame.gutter(
            context,
            sliver: SliverList.separated(
              itemCount: shown.length,
              separatorBuilder: (_, _) =>
                  Divider(indent: 58, color: context.colors.line),
              itemBuilder: (context, i) {
                final (person, note) = shown[i];
                final lesson = away.contains(person.id)
                    ? null
                    : timetable.currentForTeacher(person.id);
                return PersonTile(
                  person,
                  key: ValueKey(person.id),
                  subtitle: note,
                  live: lesson != null,
                  trailing: lesson == null
                      ? null
                      : Text(lesson.lesson.room, style: context.type.caption),
                  onTap: () => context.open(Feature.directory, arg: person.id),
                );
              },
            ),
          ),
        ),
      ],
      children: [
        Unfold(
          open: q.isEmpty,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Choices<_Group>(
              options: groups,
              value: group,
              onChanged: (g) => setState(() => _picked = g),
            ),
          ),
        ),
        if (shown.isEmpty)
          const EmptyState(
            title: 'Nobody by that name',
            message: 'Check the spelling, or try a first name.',
            moment: 1.25,
          ),
      ],
    );
  }

  static List<(Person, String?)> _sorted(List<Person> people) => [
    for (final p in [...people]..sort((a, b) => a.name.compareTo(b.name)))
      (p, null),
  ];

  /// A student's teachers, class teacher first, each with what they teach.
  static List<(Person, String?)> _teachers(
    DirectoryStore directory,
    TimetableStore timetable,
    Student student,
  ) {
    final subjects = <String, List<String>>{};
    for (final t in timetable.teachersOf(student.classId)) {
      subjects
          .putIfAbsent(t.teacherId, () => [])
          .add(DirectoryStore.subject(t.subjectId).name);
    }
    final lead = directory.homeroomTeacherOf(student.id);
    final own = classTeacher(directory, directory.classById(student.classId));
    return [
      (
        lead,
        [
          own == null
              ? 'Looks after ${student.classId} for now'
              : 'Class teacher',
          if (subjects[lead.id] case final s?) Fmt.list(s),
        ].join(', '),
      ),
      for (final MapEntry(:key, :value) in subjects.entries)
        if (key != lead.id) (directory.person(key), Fmt.list(value)),
    ];
  }
}
