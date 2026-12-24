import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'week_owner.dart';

/// Roles the rest of the app always needs someone in: requests, tickets, fees
/// and fines are sent to them.
const _neverEmpty = {
  Role.admin,
  Role.accountant,
  Role.librarian,
  Role.frontDesk,
};

/// Why someone cannot be marked as left yet, or null when they can.
String? reasonToStay(DirectoryStore directory, Person person, String meId) {
  if (person.id == meId) {
    return 'This is you, so someone else has to mark you as left.';
  }
  switch (person) {
    case Staff s when _neverEmpty.contains(s.role):
      final others = directory.staffMembers.where(
        (o) => o.role == s.role && o.id != s.id,
      );
      return others.isNotEmpty
          ? null
          : '${s.displayName} is the only '
                '${s.role == Role.frontDesk ? 'person at the front desk' : s.role.label.toLowerCase()}. '
                'Add someone else before they leave.';
    case Guardian g:
      final children = directory.childrenOf(g.id);
      final alone = [
        for (final c in children)
          if (directory.guardiansOf(c.id).length == 1) c.firstName,
      ];
      return alone.isEmpty
          ? null
          : '${g.name} is the only contact for ${Fmt.list(alone)}, so they '
                'stay for as long as ${alone.length == 1 ? 'the child does' : 'the children do'}.';
    case _:
      return null;
  }
}

/// Parents with nobody else at the school once [student] has gone.
List<Guardian> _goingToo(DirectoryStore directory, Student student) => [
  for (final g in directory.guardiansOf(student.id))
    if (directory.childrenOf(g.id).every((c) => c.id == student.id)) g,
];

/// Asks, then marks someone as left. Nothing is deleted. True when they were.
Future<bool> markAsLeft(BuildContext context, Person person) async {
  final directory = context.read<DirectoryStore>();
  final timetable = context.read<TimetableStore>();
  final parents = person is Student
      ? _goingToo(directory, person)
      : const <Guardian>[];
  final lessons = lessonsAWeek(timetable, person.id);
  final leads = [
    for (final c in directory.classes)
      if (c.homeroomTeacherId == person.id) c.id,
  ];
  final sure = await confirm(
    context,
    title: 'Mark ${person.displayName} as left?',
    message: [
      'They come off every list and can no longer sign in. Their records are '
          'kept, and you can bring them back.',
      if (parents.isNotEmpty)
        '${Fmt.list([for (final g in parents) g.name])} '
            '${parents.length == 1 ? 'has' : 'have'} no other child here, so '
            'they are marked as left too.',
      if (leads.isNotEmpty) '${Fmt.list(leads)} will need a new class teacher.',
      if (lessons > 0)
        'Their ${Fmt.count(lessons, 'lesson')} a week '
            '${lessons == 1 ? 'stays' : 'stay'} in their name until you give '
            '${lessons == 1 ? 'it' : 'them'} to someone else.',
    ].join('\n\n'),
    action: 'Mark as left',
    danger: true,
  );
  if (!sure) return false;
  directory.setActive(person.id, active: false);
  for (final g in parents) {
    directory.setActive(g.id, active: false);
  }
  return true;
}

/// Undoes [markAsLeft], along with any parent who went with a student.
void bringBack(DirectoryStore directory, Person person) {
  directory.setActive(person.id, active: true);
  if (person case Student s) {
    for (final id in s.guardianIds) {
      if (directory.find(id) case final Guardian g when !g.active) {
        directory.setActive(g.id, active: true);
      }
    }
  }
}
