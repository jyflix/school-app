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

/// What has to happen before someone who has left can come back, or null when
/// they can come back right away.
String? wayBack(DirectoryStore directory, Person person) {
  if (directory.canComeBack(person)) return null;
  final children = directory.childrenOnRecord(person.id);
  return 'A parent is here for as long as a child is. Bring '
      '${children.length == 1 ? children.single.firstName : 'one of the children'} '
      'back first.';
}

/// Asks, then marks someone as left. Nothing is deleted. True when they were.
Future<bool> markAsLeft(BuildContext context, Person person) async {
  final directory = context.read<DirectoryStore>();
  final parents = person is Student
      ? directory.parentsLeavingWith(person)
      : const <Guardian>[];
  final lessons = lessonsAWeek(context.read<TimetableStore>(), person.id);
  final meetings = context
      .read<FamilyStore>()
      .slots(teacherId: person.id)
      .where((s) => s.isBooked)
      .length;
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
  final clubs = [
    for (final c in context.read<CommunityStore>().clubs)
      if (c.leadId == person.id) c.name,
  ];
  final fmt = context.fmt;
  final finance = context.read<FinanceStore>();
  final owed = person is Student
      ? finance.unpaidFor(person.id).fold(0, (sum, i) => sum + i.balance)
      : 0;
  final unpaid = [
    if (person is Staff)
      for (final m in finance.unpaidMonths(staffId: person.id))
        if (finance.payslipFor(person.id, m) == null) m,
  ];
  final route = context.read<TransportStore>().routeOfDriver(person.id);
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
      if (clubs.isNotEmpty)
        '${Fmt.list(clubs)} will need someone to run '
            '${clubs.length == 1 ? 'it' : 'them'}.',
      if (route != null) 'The ${route.name} will need a new driver.',
      if (lessons > 0)
        'Their ${Fmt.count(lessons, 'lesson')} a week '
            '${lessons == 1 ? 'needs' : 'need'} cover until you give '
            '${lessons == 1 ? 'it' : 'them'} to someone else.',
      if (context.read<HomeworkStore>().toMark(person.id).isNotEmpty)
        'Homework they have not marked goes to whoever teaches the class next.',
      if (meetings > 0)
        '${Fmt.count(meetings, 'family has', 'families have')} booked a '
            'meeting with them. They are told that it is off.',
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
  // Every store works out from this alone what no longer goes ahead, so that
  // someone who is brought back is back everywhere.
  if (sure) directory.setActive(person.id, active: false);
  return sure;
}
