import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/contact.dart';
import '../../app/nav.dart';
import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'edit_row.dart';
import 'enquiry_form.dart';
import 'leaving.dart';
import 'week_map.dart';
import 'week_owner.dart';
import 'whereabouts.dart';

/// Someone at the school: where they are now, how to reach them, and who they
/// belong to.
class PersonPage extends StatelessWidget {
  const PersonPage(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<DirectoryStore>();
    final person = directory.find(id);
    if (person == null) {
      return const PageFrame(
        title: 'People',
        children: [
          EmptyState(
            title: 'Nobody here by that name',
            message:
                'They may have been removed. Search the list to find '
                'someone else.',
            moment: 1.25,
          ),
        ],
      );
    }
    return PageFrame(
      title: person.displayName,
      children: [
        _Header(person),
        WhereaboutsPanel(person),
        ...switch (person) {
          Student s => _student(context, s),
          Guardian g => _guardian(context, g),
          Staff s => _staff(context, s),
        },
        _Contact(person),
        _Leave(person),
      ],
    );
  }

  List<Widget> _student(BuildContext context, Student s) {
    final directory = context.watch<DirectoryStore>();
    final guardians = directory.contactsOf(s.id);
    return [
      Section(
        title: 'At school',
        child: Rows(
          indent: 58,
          children: [
            RowTile(
              leading: const IconMark(Symbols.account_box_rounded, quiet: true),
              title: 'Student profile',
              subtitle: 'Attendance, results and more',
              onTap: () => context.open(Feature.studentProfile, arg: s.id),
            ),
            if (s.active)
              RowTile(
                leading: const IconMark(Symbols.groups_rounded, quiet: true),
                title: directory.classById(s.classId).label,
                subtitle:
                    'Roll number ${s.roll}, with '
                    '${classTeacherName(directory, directory.classById(s.classId))}',
                trailing: AppButton(
                  'Change',
                  kind: ButtonKind.plain,
                  small: true,
                  onPressed: () => _changeClass(context, s),
                ),
              ),
          ],
        ),
      ),
      if (guardians.isNotEmpty)
        Section(
          title: 'Family',
          child: Rows(
            indent: 58,
            children: [
              for (final g in guardians)
                PersonTile(
                  g,
                  subtitle: '${g.relation}, ${g.phone}',
                  trailing: RoundButton(
                    icon: Symbols.call_rounded,
                    label: 'Call ${g.name}',
                    color: context.colors.accent,
                    onTap: () => callNumber(context, g.phone),
                  ),
                  onTap: () => context.open(Feature.people, arg: g.id),
                ),
            ],
          ),
        ),
    ];
  }

  Future<void> _changeClass(BuildContext context, Student s) async {
    final to = await pickClass(
      context,
      title: 'Move ${s.firstName} to',
      selectedId: s.classId,
    );
    if (to == null || to.id == s.classId || !context.mounted) return;
    final directory = context.read<DirectoryStore>();
    final news = directory.moveToClass(
      s.id,
      to.id,
      by: context.read<SessionStore>().me.id,
    );
    Haptic.success(context);
    Toast.show(
      context,
      '${s.firstName} is in ${to.id} now',
      action: 'Undo',
      onAction: () => directory.undoMove(s, news),
    );
  }

  List<Widget> _guardian(BuildContext context, Guardian g) {
    final children = context.watch<DirectoryStore>().childrenOnRecord(g.id);
    return [
      Section(
        title: children.length == 1 ? 'Child' : 'Children',
        child: Rows(
          indent: 58,
          children: [
            for (final c in children)
              PersonTile(
                c,
                onTap: () => context.open(Feature.people, arg: c.id),
              ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _staff(BuildContext context, Staff s) {
    final directory = context.watch<DirectoryStore>();
    final lessons = lessonsAWeek(context.watch<TimetableStore>(), s.id);
    final leads = [
      for (final c in directory.classes)
        if (c.homeroomTeacherId == s.id) c,
    ];
    return [
      if (lessons > 0)
        Padding(padding: const EdgeInsets.only(top: 18), child: WeekMap(s)),
      if (s.subjectIds.isNotEmpty || leads.isNotEmpty)
        Section(
          title: 'Teaches',
          child: Rows(
            indent: 58,
            children: [
              for (final id in s.subjectIds)
                RowTile(
                  leading: SubjectMark(id),
                  title: DirectoryStore.subject(id).name,
                  subtitle: _classesFor(context, s, id),
                ),
              for (final c in leads)
                RowTile(
                  leading: const IconMark(Symbols.groups_rounded, quiet: true),
                  title: 'Class teacher of ${c.id}',
                  subtitle:
                      '${Fmt.count(directory.studentsIn(c.id).length, 'student')}, '
                      '${c.room}',
                  onTap: () => context.open(Feature.timetable, arg: c.id),
                ),
            ],
          ),
        ),
    ];
  }

  String _classesFor(BuildContext context, Staff s, String subjectId) {
    final classes = [
      for (final load in context.watch<TimetableStore>().teachingLoad(s.id))
        if (load.subjectId == subjectId) load.classId,
    ]..sort();
    return classes.isEmpty ? 'No classes yet' : Fmt.list(classes);
  }
}

/// Their picture, who they are, and the ways to reach them.
class _Header extends StatelessWidget {
  const _Header(this.person);

  final Person person;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final me = context.watch<SessionStore>().me;
    final since = switch (person) {
      Student s => '${s.house.label} house',
      Staff s => 'Since ${context.fmt.month(s.joined)}',
      Guardian _ => null,
    };
    final left = person.active
        ? null
        : Stamp('LEFT', color: p.badText, size: 22, angle: .16);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Avatar(person, size: 84),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(describe(context, person), style: type.heading),
                  if (since != null) Text(since, style: type.small),
                  if (left != null && context.cramped)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: left,
                    ),
                ],
              ),
            ),
            if (left != null && !context.cramped) left,
          ],
        ),
        if (person.id != me.id)
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (person.active)
                  _Reach(
                    'Message',
                    icon: Symbols.chat_bubble_rounded,
                    onTap: () {
                      final thread = context.read<ChatStore>().openWith(
                        me.id,
                        person.id,
                      );
                      context.open(Feature.chat, arg: thread.id);
                    },
                  ),
                _Reach(
                  'Call',
                  icon: Symbols.call_rounded,
                  onTap: () => callNumber(context, person.phone),
                ),
                _Reach(
                  'Email',
                  icon: Symbols.mail_rounded,
                  onTap: () => sendEmail(context, person.email),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Reach extends StatelessWidget {
  const _Reach(this.label, {required this.icon, required this.onTap});

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppButton(
    label,
    icon: icon,
    small: true,
    kind: ButtonKind.soft,
    onPressed: onTap,
  );
}

/// Phone, email and job title, changed where they stand.
class _Contact extends StatelessWidget {
  const _Contact(this.person);

  final Person person;

  @override
  Widget build(BuildContext context) {
    final directory = context.read<DirectoryStore>();
    void phone(String v) => directory.updatePerson(switch (person) {
      Student s => s.copyWith(phone: v),
      Guardian g => g.copyWith(phone: v),
      Staff s => s.copyWith(phone: v),
    });
    void email(String v) => directory.updatePerson(switch (person) {
      Student s => s.copyWith(email: v),
      Guardian g => g.copyWith(email: v),
      Staff s => s.copyWith(email: v),
    });
    return Section(
      title: 'Details',
      child: Rows(
        indent: 58,
        children: [
          EditRow(
            label: 'Phone',
            value: person.phone,
            icon: Symbols.call_rounded,
            keyboard: TextInputType.phone,
            formatters: phoneFormatters,
            problem: phoneProblem,
            onSave: phone,
          ),
          EditRow(
            label: 'Email, used to sign in',
            value: person.email,
            shown: breakable(person.email),
            icon: Symbols.mail_rounded,
            keyboard: TextInputType.emailAddress,
            problem: (t) => _emailProblem(directory, t),
            onSave: email,
          ),
          if (person case final Staff s)
            EditRow(
              label: 'Job title',
              value: s.title,
              icon: Symbols.badge_rounded,
              capitalization: TextCapitalization.sentences,
              problem: (t) => t.isEmpty ? 'Enter what they do here.' : null,
              onSave: (t) => directory.updatePerson(s.copyWith(title: t)),
            ),
        ],
      ),
    );
  }

  String? _emailProblem(DirectoryStore directory, String text) {
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text)) {
      return 'Enter a full address, such as name@school.org.';
    }
    final taken = directory.people
        .where(
          (p) =>
              p.id != person.id && p.email.toLowerCase() == text.toLowerCase(),
        )
        .firstOrNull;
    return taken == null ? null : '${taken.displayName} already uses this one.';
  }
}

/// The way out of the school, and back again.
class _Leave extends StatelessWidget {
  const _Leave(this.person);

  final Person person;

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<DirectoryStore>();
    final me = context.watch<SessionStore>().me;
    if (!person.active) {
      final way = wayBack(directory, person);
      return Padding(
        padding: const EdgeInsets.only(top: 28),
        child: Note(
          [
            '${person.displayName} has left. Their records are kept, but they '
                'are on no lists and cannot sign in.',
            ?way,
          ].join('\n\n'),
          icon: Symbols.door_open_rounded,
          action: way == null ? 'Bring them back' : null,
          onAction: () {
            directory.setActive(person.id, active: true);
            Haptic.success(context);
          },
        ),
      );
    }
    final reason = reasonToStay(directory, person, me.id);
    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: reason != null
          ? Text(reason, style: context.type.small)
          : Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton(
                'Mark as left',
                kind: ButtonKind.danger,
                small: true,
                onPressed: () => markAsLeft(context, person),
              ),
            ),
    );
  }
}
