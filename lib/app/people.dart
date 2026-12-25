import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/core.dart';
import '../data/data.dart';

/// A line that says who someone is: "Grade 8B", "Maya and Leo's parent",
/// "Science teacher".
String describe(BuildContext context, Person person) {
  final directory = context.read<DirectoryStore>();
  return switch (person) {
    Student s => directory.classById(s.classId).label,
    Guardian g =>
      "${Fmt.list([for (final c in directory.childrenOnRecord(g.id)) c.firstName])}'s "
          '${g.relation.toLowerCase()}',
    Staff s => s.title,
  };
}

/// Whose account shows a role in the demo: the usual one, or someone else with
/// that role once they have left the school.
Person demoAccount(DirectoryStore directory, Role role) {
  final usual = directory.person(Cast.demoFor[role]!);
  if (usual.active) return usual;
  return directory.people
          .where((p) => p.active && p.role == role)
          .firstOrNull ??
      usual;
}

/// Whether [me] can look [other] up and write to them. Staff can find anyone.
/// Students find staff and their own class; parents find staff and their own
/// children.
bool canFind(Person me, Person other) => switch (me) {
  Staff() => true,
  Student s => switch (other) {
    Staff() => true,
    Student o => o.classId == s.classId,
    Guardian() => s.guardianIds.contains(other.id),
  },
  Guardian g => other is Staff || g.childIds.contains(other.id),
};

/// Whether [me] is shown [other]'s phone number. Teachers are reached by chat
/// and email; the front desk and the drivers can be called by families.
bool canCall(Person me, Person other) => switch (me) {
  Staff() => true,
  Guardian g =>
    g.childIds.contains(other.id) ||
        other.role == Role.frontDesk ||
        other.role == Role.driver,
  Student s => s.guardianIds.contains(other.id),
};

/// A person in a list.
class PersonTile extends StatelessWidget {
  const PersonTile(
    this.person, {
    super.key,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.live = false,
  });

  final Person person;

  /// Defaults to [describe].
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Shows the sun dot, e.g. for someone who is here right now.
  final bool live;

  @override
  Widget build(BuildContext context) => RowTile(
    leading: Avatar(person, live: live),
    title: person.displayName,
    subtitle: subtitle ?? describe(context, person),
    trailing: trailing,
    onTap: onTap,
  );
}

/// Opens a searchable list of people and returns the one picked.
Future<Person?> pickPerson(
  BuildContext context, {
  required String title,
  required List<Person> from,
  String hint = 'Search by name',
}) => showSheet<Person>(
  context,
  title: title,
  builder: (context) => _PersonPicker(from: from, hint: hint),
);

/// Picks a student, from one class or from the whole school.
Future<Student?> pickStudent(
  BuildContext context, {
  String title = 'Choose a student',
  String? classId,
}) async {
  final directory = context.read<DirectoryStore>();
  final person = await pickPerson(
    context,
    title: title,
    from: classId == null ? directory.students : directory.studentsIn(classId),
  );
  return person as Student?;
}

/// Who looks after a class, or null while the last one has left and nobody has
/// taken over.
Staff? classTeacher(DirectoryStore directory, SchoolClass c) =>
    switch (directory.find(c.homeroomTeacherId)) {
      final Staff s when s.active => s,
      _ => null,
    };

/// Their name, or that there is nobody.
String classTeacherName(DirectoryStore directory, SchoolClass c) =>
    classTeacher(directory, c)?.displayName ?? 'no class teacher';

/// Who to go to about a class: `Mr Okafor`, or `Dr Cho, for now` while the
/// principal stands in.
String classLeadName(DirectoryStore directory, SchoolClass c) =>
    classTeacher(directory, c)?.displayName ??
    '${directory.leadOf(c.id).displayName}, for now';

/// What that person is to the class.
String classLeadRole(DirectoryStore directory, SchoolClass c) =>
    classTeacher(directory, c) == null
    ? 'Looks after ${c.id} for now'
    : 'Class teacher';

/// Picks a class from the ones given, or from every class.
Future<SchoolClass?> pickClass(
  BuildContext context, {
  String title = 'Choose a class',
  List<SchoolClass>? from,
  String? selectedId,
}) {
  final all = from ?? context.read<DirectoryStore>().classes;
  final directory = context.read<DirectoryStore>();
  return pickOne<SchoolClass>(
    context,
    title: title,
    options: all,
    label: (c) => c.label,
    detail: (c) =>
        '${Fmt.count(directory.studentsIn(c.id).length, 'student')}, '
        '${classTeacherName(directory, c)}',
    selected: all.where((c) => c.id == selectedId).firstOrNull,
  );
}

class _PersonPicker extends StatefulWidget {
  const _PersonPicker({required this.from, required this.hint});

  final List<Person> from;
  final String hint;

  @override
  State<_PersonPicker> createState() => _PersonPickerState();
}

class _PersonPickerState extends State<_PersonPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final found = [
      for (final p in widget.from)
        if (q.isEmpty ||
            DirectoryStore.match(p, q) != null ||
            describe(context, p).toLowerCase().contains(q))
          p,
    ];
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .56,
      child: Column(
        children: [
          SearchField(
            hint: widget.hint,
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: found.isEmpty
                ? const SingleChildScrollView(
                    child: EmptyState(
                      title: 'Nobody by that name',
                      message: 'Check the spelling, or try a class like 8B.',
                      compact: true,
                      moment: 1.25,
                    ),
                  )
                : ListView.separated(
                    itemCount: found.length,
                    separatorBuilder: (_, _) =>
                        Divider(indent: 58, color: context.colors.line),
                    itemBuilder: (context, i) => PersonTile(
                      found[i],
                      onTap: () => Navigator.pop(context, found[i]),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
