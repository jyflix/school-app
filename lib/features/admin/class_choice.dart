import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';

/// Asks which class an applicant is joining. Null when nobody was placed.
Future<SchoolClass?> chooseClassFor(BuildContext context, Applicant a) =>
    showSheet<SchoolClass>(
      context,
      title: 'Choose a class for ${a.name}',
      builder: (context) => _ClassChoice(a),
    );

class _ClassChoice extends StatefulWidget {
  const _ClassChoice(this.applicant);

  final Applicant applicant;

  @override
  State<_ClassChoice> createState() => _ClassChoiceState();
}

class _ClassChoiceState extends State<_ClassChoice> {
  String? _chosen;
  bool _others = false;

  @override
  Widget build(BuildContext context) {
    final a = widget.applicant;
    final directory = context.watch<DirectoryStore>();
    int size(SchoolClass c) => directory.studentsIn(c.id).length;
    final own = [
      for (final c in directory.classes)
        if (c.grade == a.grade) c,
    ]..sort((x, y) => size(x) - size(y));
    final others = [
      for (final c in directory.classes)
        if (c.grade != a.grade) c,
    ];
    final chosen =
        directory.classes.where((c) => c.id == _chosen).firstOrNull ??
        own.firstOrNull;
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;

    Widget doors(List<SchoolClass> classes) => LayoutBuilder(
      builder: (context, box) => Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final c in classes)
            SizedBox(
              width: large ? box.maxWidth : (box.maxWidth - 12) / 2,
              child: _Door(
                c,
                size: size(c),
                teacher: classTeacherName(directory, c),
                chosen: c.id == chosen?.id,
                onTap: () => setState(() => _chosen = c.id),
              ),
            ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (own.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Text(
              'There is no Grade ${a.grade} class, so choose from the others.',
              style: context.type.small,
            ),
          )
        else
          doors(own),
        if (own.isNotEmpty)
          AppButton(
            _others ? 'Hide other grades' : 'Show other grades',
            kind: ButtonKind.plain,
            small: true,
            onPressed: () => setState(() => _others = !_others),
          ),
        Unfold(open: _others || own.isEmpty, child: doors(others)),
        const SizedBox(height: 18),
        AppButton(
          chosen == null ? 'Choose a class' : 'Enrol in ${chosen.id}',
          wide: true,
          onPressed: chosen == null
              ? null
              : () => Navigator.pop(context, chosen),
        ),
      ],
    );
  }
}

/// A class seen from its door: a seat for everyone in it, and one more for the
/// person who may be joining.
class _Door extends StatelessWidget {
  const _Door(
    this.schoolClass, {
    required this.size,
    required this.teacher,
    required this.chosen,
    required this.onTap,
  });

  final SchoolClass schoolClass;
  final int size;
  final String teacher;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    return Pressable(
      onTap: onTap,
      selected: chosen,
      radius: Corners.panel,
      child: AnimatedContainer(
        duration: context.motion(Motion.base),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: chosen ? p.wash : p.surface,
          borderRadius: BorderRadius.circular(Corners.panel),
          border: Border.all(
            color: chosen ? p.accent : Colors.transparent,
            width: 2,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(schoolClass.id, style: type.title)),
                Icon(
                  chosen
                      ? Symbols.radio_button_checked_rounded
                      : Symbols.radio_button_unchecked_rounded,
                  size: 22,
                  color: chosen ? p.accent : p.inkFaint,
                ),
              ],
            ),
            const SizedBox(height: 10),
            ExcludeSemantics(
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < size; i++) _Seat(p.inkFaint),
                  // The new seat only fills in for the class that is chosen.
                  AnimatedScale(
                    scale: chosen ? 1.25 : 1,
                    duration: context.motion(Motion.slow),
                    curve: Motion.pop,
                    child: _Seat(p.accent, empty: !chosen),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              Fmt.count(size, 'student'),
              style: type.row.copyWith(fontSize: 15.5),
            ),
            Text('$teacher\n${schoolClass.room}', style: type.small),
          ],
        ),
      ),
    );
  }
}

class _Seat extends StatelessWidget {
  const _Seat(this.color, {this.empty = false});

  final Color color;
  final bool empty;

  @override
  Widget build(BuildContext context) => Container(
    width: 11,
    height: 11,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: empty ? null : color,
      border: empty ? Border.all(color: color, width: 1.5) : null,
    ),
  );
}
