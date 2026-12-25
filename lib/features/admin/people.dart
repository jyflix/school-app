import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'add_person.dart';

/// Which part of the school a list shows.
enum _Kind { students, parents, staff, left }

/// Everyone at the school: find someone by name, or go through a class.
class PeoplePage extends StatefulWidget {
  const PeoplePage({super.key});

  @override
  State<PeoplePage> createState() => _PeoplePageState();
}

class _PeoplePageState extends State<PeoplePage> {
  _Kind _kind = _Kind.students;
  String? _classId;
  String _query = '';

  /// Someone added on this visit, kept at the top so they are easy to find.
  String? _added;

  Future<void> _add() async {
    final id = await context.push<String>(
      AddPersonPage(staff: _kind == _Kind.staff),
    );
    if (id == null || !mounted) return;
    final person = context.read<DirectoryStore>().person(id);
    setState(() {
      _added = id;
      _kind = person is Staff ? _Kind.staff : _Kind.students;
      _classId = null;
    });
  }

  List<Person> _shown(DirectoryStore directory) {
    final classId = _classId;
    final List<Person> people = switch (_kind) {
      _Kind.students => [
        for (final s in directory.students)
          if (classId == null || s.classId == classId) s,
      ],
      _Kind.parents => [
        for (final g in directory.guardians)
          if (classId == null ||
              directory.childrenOf(g.id).any((c) => c.classId == classId))
            g,
      ],
      _Kind.staff => directory.staffMembers,
      _Kind.left => [
        for (final p in directory.people)
          if (!p.active) p,
      ],
    };
    return people..sort((a, b) {
      final last = a.lastName.toLowerCase().compareTo(b.lastName.toLowerCase());
      return last != 0 ? last : a.name.compareTo(b.name);
    });
  }

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<DirectoryStore>();
    final text = MediaQuery.textScalerOf(context).scale(10) / 10;
    final searching = _query.trim().isNotEmpty;
    final someLeft = directory.people.any((p) => !p.active);
    // The last person who left may have come back.
    if (_kind == _Kind.left && !someLeft) _kind = _Kind.students;
    return PageFrame(
      title: 'People',
      pinnedHeight: 46 + 14 * text,
      pinned: SearchField(
        hint: 'Search everyone by name',
        onChanged: (v) => setState(() => _query = v),
      ),
      floating: FloatingAction(
        'Add someone',
        icon: Symbols.person_add_rounded,
        onTap: _add,
      ),
      slivers: searching
          ? _found(context, directory)
          : [
              if (directory.find(_added) case final person?)
                PageFrame.gutter(
                  context,
                  sliver: SliverToBoxAdapter(child: _JustAdded(person)),
                ),
              FreshSliver(
                value: (_kind, _classId),
                sliver: SliverMainAxisGroup(
                  slivers: _byLetter(context, _shown(directory)),
                ),
              ),
            ],
      children: [
        if (!searching)
          _Filters(
            kind: _kind,
            classId: _classId,
            someLeft: someLeft,
            onKind: (k) => setState(() => _kind = k),
            onClass: (c) => setState(() => _classId = c),
          ),
      ],
    );
  }

  /// Search looks at everyone, whatever is chosen, and says who each is.
  List<Widget> _found(BuildContext context, DirectoryStore directory) {
    final found = directory.search(_query);
    if (found.isEmpty) {
      return [
        PageFrame.gutter(
          context,
          sliver: SliverToBoxAdapter(
            child: EmptyState(
              title: 'Nobody called "${_query.trim()}"',
              message: 'Check the spelling, or try only the first few letters.',
              compact: true,
              moment: 1.25,
            ),
          ),
        ),
      ];
    }
    return [_list(context, found)];
  }

  List<Widget> _byLetter(BuildContext context, List<Person> people) {
    final letters = <String, List<Person>>{};
    for (final p in people) {
      final letter = p.lastName.characters.firstOrNull ?? '#';
      (letters[letter.toUpperCase()] ??= []).add(p);
    }
    return [
      for (final MapEntry(key: letter, value: group) in letters.entries)
        SliverMainAxisGroup(
          key: ValueKey('$_kind $_classId $letter'),
          slivers: [
            PinnedHeaderSliver(child: _Letter(letter)),
            _list(context, group),
          ],
        ),
    ];
  }

  Widget _list(BuildContext context, List<Person> people) => PageFrame.gutter(
    context,
    sliver: SliverList.separated(
      itemCount: people.length,
      separatorBuilder: (context, _) => Padding(
        padding: const EdgeInsetsDirectional.only(start: 58),
        child: Container(height: 1, color: context.colors.line),
      ),
      itemBuilder: (context, i) => PersonRow(
        people[i],
        key: ValueKey(people[i].id),
        showClass: _classId == null || _query.trim().isNotEmpty,
      ),
    ),
  );
}

/// Students, parents or staff, and which class.
class _Filters extends StatelessWidget {
  const _Filters({
    required this.kind,
    required this.classId,
    required this.someLeft,
    required this.onKind,
    required this.onClass,
  });

  final _Kind kind;
  final String? classId;
  final bool someLeft;
  final ValueChanged<_Kind> onKind;
  final ValueChanged<String?> onClass;

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<DirectoryStore>();
    final byClass = kind == _Kind.students || kind == _Kind.parents;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Choices<_Kind>(
          options: [
            (_Kind.students, 'Students'),
            (_Kind.parents, 'Parents'),
            (_Kind.staff, 'Staff'),
            if (someLeft) (_Kind.left, 'Left'),
          ],
          value: kind,
          onChanged: onKind,
        ),
        Unfold(
          open: byClass,
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Choices<String?>(
              options: [
                (null, 'All classes'),
                for (final c in directory.classes) (c.id, c.id),
              ],
              value: classId,
              onChanged: onClass,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Text(_summary(directory), style: context.type.small),
        ),
      ],
    );
  }

  String _summary(DirectoryStore directory) {
    if (kind == _Kind.staff) {
      return Fmt.count(directory.staffMembers.length, 'person', 'people');
    }
    if (kind == _Kind.left) {
      return 'Kept on record. Open one to bring them back.';
    }
    final parents = kind == _Kind.parents;
    if (classId case final id?) {
      final c = directory.classById(id);
      final students = directory.studentsIn(id);
      final families = {
        for (final s in students)
          for (final g in directory.guardiansOf(s.id)) g.id,
      };
      return '${parents ? Fmt.count(families.length, 'parent') : Fmt.count(students.length, 'student')}. '
          '${switch (classTeacher(directory, c)) {
            final t? => 'Class teacher ${t.displayName}',
            null => 'No class teacher',
          }}, ${c.room}.';
    }
    return parents
        ? Fmt.count(directory.guardians.length, 'parent')
        : Fmt.count(directory.students.length, 'student');
  }
}

/// A letter between groups of names. It stays at the top while its names pass.
class _Letter extends StatelessWidget {
  const _Letter(this.letter);

  final String letter;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.colors.canvas,
    child: Padding(
      padding: EdgeInsets.fromLTRB(PageFrame.margin(context), 12, 20, 4),
      child: Semantics(
        header: true,
        child: Text(
          letter,
          style: context.type.heading.copyWith(color: context.colors.inkSoft),
        ),
      ),
    ),
  );
}

/// Someone in the list. Opens their page.
class PersonRow extends StatelessWidget {
  const PersonRow(this.person, {super.key, this.showClass = true});

  final Person person;

  /// Off when the whole list is one class.
  final bool showClass;

  @override
  Widget build(BuildContext context) {
    final directory = context.read<DirectoryStore>();
    return PersonTile(
      person,
      subtitle: switch (person) {
        Student s when !showClass => 'Roll number ${s.roll}',
        Guardian g when directory.childrenOf(g.id).isEmpty => g.relation,
        _ => null,
      },
      onTap: () => context.open(Feature.people, arg: person.id),
    );
  }
}

/// The person who was just added, before the rest of the list.
class _JustAdded extends StatelessWidget {
  const _JustAdded(this.person);

  final Person person;

  @override
  Widget build(BuildContext context) => Reveal(
    key: ValueKey(person.id),
    order: 3,
    from: const Offset(0, 30),
    child: Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 8),
      child: Panel(
        color: context.colors.wash,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              spacing: 8,
              children: [
                DrawnTick(color: context.colors.good, size: 20),
                Text(
                  'Just added',
                  style: context.type.label.copyWith(fontSize: 15),
                ),
              ],
            ),
            PersonRow(person),
          ],
        ),
      ),
    ),
  );
}
