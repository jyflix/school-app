import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'week_owner.dart';

/// Why someone cannot be marked as left yet, or null when they can.
String? reasonToStay(DirectoryStore directory, Person person, String meId) {
  if (person.id == meId) {
    return 'This is you, so someone else has to mark you as left.';
  }
  switch (person) {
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
  final leave = context.read<LeaveStore>();
  final canteen = context.read<CanteenStore>();
  final parents = person is Student
      ? _goingToo(directory, person)
      : const <Guardian>[];
  final lessons = lessonsAWeek(timetable, person.id);
  final lastOffice =
      person is Staff &&
      const {
        Role.accountant,
        Role.librarian,
        Role.frontDesk,
      }.contains(person.role) &&
      !directory.staffMembers.any(
        (s) => s.role == person.role && s.id != person.id,
      );
  final leads = [
    for (final c in directory.classes)
      if (c.homeroomTeacherId == person.id) c.id,
  ];
  final fmt = context.fmt;
  final finance = context.read<FinanceStore>();
  final owed = person is Student
      ? finance.unpaidFor(person.id).fold(0, (sum, i) => sum + i.balance)
      : 0;
  final unpaid = person is Staff
      ? finance.unpaidMonths(staffId: person.id)
      : const <DateTime>[];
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
      if (lastOffice)
        'Nobody else has this job. Until someone does, messages for the '
            '${person.role.label.toLowerCase()} come to you.',
      if (leads.isNotEmpty) '${Fmt.list(leads)} will need a new class teacher.',
      if (lessons > 0)
        'Their ${Fmt.count(lessons, 'lesson')} a week '
            '${lessons == 1 ? 'needs' : 'need'} cover until you give '
            '${lessons == 1 ? 'it' : 'them'} to someone else.',
      if (owed > 0)
        'They still have ${fmt.money(owed)} in fees to pay. Those bills stay '
            'open, and the accountant can still reach the family.',
      if (unpaid.isNotEmpty)
        'Their pay for ${Fmt.list([for (final m in unpaid) fmt.month(m)])} has '
            'not gone out yet, so they stay on the payroll for it.',
    ].join('\n\n'),
    action: 'Mark as left',
    danger: true,
  );
  if (!sure) return false;
  directory.setActive(person.id, active: false);
  for (final g in parents) {
    directory.setActive(g.id, active: false);
  }
  timetable.realignCovers();
  // Nor is lunch cooked for them. What was paid goes back to the wallet.
  if (person is Student) canteen.cancelAhead(person.id);
  // Nobody has to decide about time off for someone who has gone.
  for (final asker in {
    person.id,
    if (person is Student) ...person.guardianIds,
  }) {
    for (final r in leave.madeBy(asker)) {
      if (r.personId == person.id) leave.withdraw(r.id);
    }
  }
  return true;
}

/// Undoes [markAsLeft], along with any parent who went with a student.
void bringBack(BuildContext context, Person person) {
  final directory = context.read<DirectoryStore>();
  directory.setActive(person.id, active: true);
  if (person case Student s) {
    for (final id in s.guardianIds) {
      if (directory.find(id) case final Guardian g when !g.active) {
        directory.setActive(g.id, active: true);
      }
    }
  }
  context.read<TimetableStore>().realignCovers();
}
