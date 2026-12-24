import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// Whose week is on the chart: a class's or a teacher's.
@immutable
class WeekOwner {
  const WeekOwner.ofClass(this.id) : isClass = true;
  const WeekOwner.ofTeacher(this.id) : isClass = false;

  /// What a link such as `timetable:8B` or `timetable:tch-okafor` points to, or
  /// null when it is nobody.
  static WeekOwner? find(DirectoryStore directory, String? id) {
    if (id == null) return null;
    if (directory.classes.any((c) => c.id == id)) return WeekOwner.ofClass(id);
    return directory.find(id) is Staff ? WeekOwner.ofTeacher(id) : null;
  }

  final String id;
  final bool isClass;

  String name(DirectoryStore directory) =>
      isClass ? directory.classById(id).label : directory.nameOf(id);

  @override
  bool operator ==(Object other) =>
      other is WeekOwner && other.id == id && other.isClass == isClass;

  @override
  int get hashCode => Object.hash(id, isClass);
}

/// Everyone who has lessons, by last name.
List<Staff> teachersWithLessons(
  DirectoryStore directory,
  TimetableStore timetable,
) => [
  for (final s in directory.staffMembers)
    if (s.role == Role.teacher || timetable.teachingLoad(s.id).isNotEmpty) s,
]..sort((a, b) => a.lastName.compareTo(b.lastName));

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

/// How many lessons someone teaches in a normal week.
int lessonsAWeek(TimetableStore timetable, String teacherId) => [
  for (var day = DateTime.monday; day <= DateTime.friday; day++)
    ...timetable.weekly(teacherId: teacherId, weekday: day),
].length;

/// Steps through classes or teachers one at a time, or picks one from a list.
class WeekChooser extends StatelessWidget {
  const WeekChooser({super.key, required this.value, required this.onChanged});

  final WeekOwner value;
  final ValueChanged<WeekOwner> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final directory = context.watch<DirectoryStore>();
    final timetable = context.watch<TimetableStore>();
    final all = value.isClass
        ? [for (final c in directory.classes) WeekOwner.ofClass(c.id)]
        : [
            for (final t in teachersWithLessons(directory, timetable))
              WeekOwner.ofTeacher(t.id),
          ];
    final index = all.indexOf(value);
    void step(int by) => onChanged(all[(index + by) % all.length]);
    final name = value.name(directory);
    return Row(
      children: [
        RoundButton(
          icon: Symbols.chevron_left_rounded,
          label: value.isClass ? 'Previous class' : 'Previous teacher',
          background: p.surface,
          onTap: index < 0 || all.length < 2 ? null : () => step(-1),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Pressable(
            onTap: () async {
              final picked = await pickWeekOwner(context, value);
              if (picked != null) onChanged(picked);
            },
            label: '$name. Choose another class or teacher',
            excludeChildSemantics: true,
            radius: 23,
            dip: .985,
            child: Container(
              constraints: const BoxConstraints(minHeight: 46),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: p.wash,
                borderRadius: BorderRadius.circular(23),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Swap(
                      value: name,
                      alignment: Alignment.center,
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.heading,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(Symbols.unfold_more_rounded, size: 20, color: p.inkSoft),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        RoundButton(
          icon: Symbols.chevron_right_rounded,
          label: value.isClass ? 'Next class' : 'Next teacher',
          background: p.surface,
          onTap: index < 0 || all.length < 2 ? null : () => step(1),
        ),
      ],
    );
  }
}

/// Lists every class and every teacher. Returns the one picked.
Future<WeekOwner?> pickWeekOwner(BuildContext context, WeekOwner current) =>
    showSheet<WeekOwner>(
      context,
      title: 'Whose week?',
      builder: (_) => _OwnerList(current),
    );

class _OwnerList extends StatefulWidget {
  const _OwnerList(this.current);

  final WeekOwner current;

  @override
  State<_OwnerList> createState() => _OwnerListState();
}

class _OwnerListState extends State<_OwnerList> {
  late bool _classes = widget.current.isClass;

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<DirectoryStore>();
    final timetable = context.watch<TimetableStore>();
    final tick = Icon(
      Symbols.check_circle_rounded,
      fill: 1,
      color: context.colors.accent,
    );
    void pick(WeekOwner o) => Navigator.pop(context, o);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Segments(
          options: const [(true, 'Classes'), (false, 'Teachers')],
          value: _classes,
          onChanged: (v) => setState(() => _classes = v),
        ),
        const SizedBox(height: 10),
        if (_classes)
          Rows(
            children: [
              for (final c in directory.classes)
                RowTile(
                  title: c.label,
                  subtitle: '${c.room}, ${classTeacherName(directory, c)}',
                  trailing: widget.current == WeekOwner.ofClass(c.id)
                      ? tick
                      : const SizedBox.shrink(),
                  onTap: () => pick(WeekOwner.ofClass(c.id)),
                ),
            ],
          )
        else
          Rows(
            indent: 58,
            children: [
              for (final t in teachersWithLessons(directory, timetable))
                RowTile(
                  leading: Avatar(t),
                  title: t.displayName,
                  subtitle: Fmt.count(
                    lessonsAWeek(timetable, t.id),
                    'lesson a week',
                    'lessons a week',
                  ),
                  trailing: widget.current == WeekOwner.ofTeacher(t.id)
                      ? tick
                      : const SizedBox.shrink(),
                  onTap: () => pick(WeekOwner.ofTeacher(t.id)),
                ),
            ],
          ),
      ],
    );
  }
}
