import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'looks.dart';

/// Picks who to write to: one person, or a few for a group.
class NewChatPage extends StatefulWidget {
  const NewChatPage({super.key});

  @override
  State<NewChatPage> createState() => _NewChatPageState();
}

class _NewChatPageState extends State<NewChatPage> {
  String _query = '';
  bool _group = false;
  final _chosen = <Person>[];

  /// Closes this page, then opens the conversation, so Back goes to the list.
  void _go(ChatThread thread) {
    final navigator = Navigator.of(context);
    navigator.pop();
    navigator.context.open(Feature.chat, arg: thread.id);
  }

  void _tap(Person person) {
    if (!_group) {
      final chat = context.read<ChatStore>();
      _go(chat.openWith(context.read<SessionStore>().me.id, person.id));
      return;
    }
    Haptic.tick(context);
    setState(() {
      if (!_chosen.remove(person)) _chosen.add(person);
    });
  }

  Future<void> _nameGroup() async {
    final name = await showSheet<String>(
      context,
      title: 'Name the group',
      builder: (_) => const _GroupName(),
    );
    if (name == null || !mounted) return;
    _go(
      context.read<ChatStore>().createGroup(name, [
        context.read<SessionStore>().me.id,
        for (final p in _chosen) p.id,
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final directory = context.watch<DirectoryStore>();
    final me = context.watch<SessionStore>().me;
    final q = _query.trim();
    final found = [
      for (final person
          in q.isEmpty ? _usual(directory, me) : directory.search(q))
        if (person.id != me.id && canFind(me, person)) person,
    ];
    return PageFrame(
      title: _group ? 'New group' : 'New message',
      actions: [
        AppButton(
          _group ? 'Just one person' : 'Make a group',
          kind: ButtonKind.plain,
          small: true,
          onPressed: () => setState(() {
            _group = !_group;
            _chosen.clear();
          }),
        ),
      ],
      pinned: SearchField(
        hint: 'Search by name',
        onChanged: (v) => setState(() => _query = v),
      ),
      bottom: _group
          ? AppButton(
              _chosen.length < 2
                  ? 'Choose at least two people'
                  : 'Continue with ${_chosen.length} people',
              wide: true,
              onPressed: _chosen.length < 2 ? null : _nameGroup,
            )
          : null,
      slivers: [
        PageFrame.gutter(
          context,
          sliver: SliverList.separated(
            itemCount: found.length,
            separatorBuilder: (_, _) => Divider(indent: 58, color: p.line),
            itemBuilder: (context, i) {
              final person = found[i];
              final chosen = _chosen.contains(person);
              return PersonTile(
                person,
                key: ValueKey(person.id),
                onTap: () => _tap(person),
                trailing: _group
                    ? AnimatedContainer(
                        duration: context.motion(Motion.base),
                        width: 28,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: chosen ? p.accent : null,
                          shape: BoxShape.circle,
                          border: chosen
                              ? null
                              : Border.all(color: p.inkFaint, width: 2),
                        ),
                        child: chosen
                            ? DrawnTick(size: 17, color: p.onAccent)
                            : null,
                      )
                    : null,
              );
            },
          ),
        ),
      ],
      children: [
        Unfold(
          open: _chosen.isNotEmpty,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Wrap(
              spacing: 12,
              runSpacing: 10,
              children: [
                for (final person in _chosen)
                  Reveal(
                    key: ValueKey(person.id),
                    scale: .3,
                    from: const Offset(0, 24),
                    duration: Motion.base,
                    child: Pressable(
                      onTap: () => _tap(person),
                      label: 'Take out ${person.displayName}',
                      radius: 26,
                      child: Avatar(person, size: 48),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (found.isEmpty)
          const EmptyState(
            title: 'Nobody by that name',
            message: 'You can write to school staff and people in your class.',
            moment: 1.25,
          ),
      ],
    );
  }

  /// Who someone most likely wants, before they type a name.
  List<Person> _usual(DirectoryStore directory, Person me) {
    final timetable = context.read<TimetableStore>();
    Iterable<Person> teachersOf(String classId) =>
        {for (final t in timetable.teachersOf(classId)) t.teacherId}
            .map(directory.person);
    final people = switch (me) {
      Student s => [
        directory.homeroomTeacherOf(s.id),
        ...teachersOf(s.classId),
        ...directory.studentsIn(s.classId),
      ],
      Guardian g => [
        for (final c in directory.childrenOf(g.id))
          directory.homeroomTeacherOf(c.id),
        for (final c in directory.childrenOf(g.id)) ...teachersOf(c.classId),
        directory.firstWithRole(Role.frontDesk),
        ...directory.childrenOf(g.id),
      ],
      Staff s => [
        ...byLastName(directory.staffMembers),
        for (final c in directory.homeroomsOf(s.id))
          for (final student in directory.studentsIn(c.id))
            ...directory.guardiansOf(student.id),
      ],
    };
    return people.toSet().toList();
  }
}

class _GroupName extends StatefulWidget {
  const _GroupName();

  @override
  State<_GroupName> createState() => _GroupNameState();
}

class _GroupNameState extends State<_GroupName> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _name,
    builder: (context, value, _) {
      final name = value.text.trim();
      void done() {
        if (name.isNotEmpty) Navigator.pop(context, name);
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KeepWriting(
            fields: [_name],
            child: AppField(
              controller: _name,
              hint: 'Science fair crew',
              autofocus: true,
              maxLength: 30,
              action: TextInputAction.done,
              onSubmitted: (_) => done(),
            ),
          ),
          const SizedBox(height: 18),
          AppButton(
            'Start the group',
            wide: true,
            onPressed: name.isEmpty ? null : done,
          ),
        ],
      );
    },
  );
}
