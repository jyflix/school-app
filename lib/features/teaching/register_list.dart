import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'helpers.dart';
import 'register_sheet.dart';

/// The same register as rows, for people who prefer one and for large text.
class RegisterList extends StatelessWidget {
  const RegisterList({super.key, required this.sheet, required this.onPick});

  final RegisterSheet sheet;
  final void Function(Student student, AttendanceMark mark) onPick;

  @override
  Widget build(BuildContext context) => Rows(
    children: [
      for (final s in sheet.students)
        _Line(
          key: ValueKey(s.id),
          student: s,
          mark: sheet.marks[s.id]!,
          ticked: sheet.isTicked(s.id),
          note: sheet.noteFor(s.id)?.full,
          options: [
            AttendanceMark.present,
            AttendanceMark.late,
            AttendanceMark.absent,
            if (sheet.mayExcuse(s.id)) AttendanceMark.excused,
          ],
          onPick: (m) => onPick(s, m),
        ),
    ],
  );
}

class _Line extends StatelessWidget {
  const _Line({
    super.key,
    required this.student,
    required this.mark,
    required this.ticked,
    required this.note,
    required this.options,
    required this.onPick,
  });

  final Student student;
  final AttendanceMark mark;
  final bool ticked;
  final String? note;
  final List<AttendanceMark> options;
  final ValueChanged<AttendanceMark> onPick;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final quiet = mark == AttendanceMark.present && !ticked;
    final name = Row(
      children: [
        Avatar(student, size: 38),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(student.name, style: type.row),
              Swap(
                value: (mark, note),
                child: Text(
                  [markWord(mark), ?note].join(', '),
                  style: type.small,
                ),
              ),
            ],
          ),
        ),
      ],
    );
    final picks = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        for (final m in options)
          _Pick(
            m,
            selected: m == mark && !quiet,
            label: '${student.name}, ${markWord(m).toLowerCase()}',
            onTap: () => onPick(m),
          ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: LayoutBuilder(
        builder: (context, box) {
          final room = box.maxWidth - 60 - options.length * 48;
          // Large names push the choices onto a line of their own.
          final beside = room > MediaQuery.textScalerOf(context).scale(88);
          return beside
              ? Row(
                  children: [
                    Expanded(child: name),
                    const SizedBox(width: 10),
                    picks,
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    name,
                    const SizedBox(height: 6),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: picks,
                    ),
                  ],
                );
        },
      ),
    );
  }
}

class _Pick extends StatelessWidget {
  const _Pick(
    this.mark, {
    required this.selected,
    required this.label,
    required this.onTap,
  });

  final AttendanceMark mark;
  final bool selected;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final (fill, ink) = markColors(mark, p);
    return Pressable(
      onTap: onTap,
      label: label,
      selected: selected,
      excludeChildSemantics: true,
      dip: .88,
      radius: 22,
      child: AnimatedContainer(
        duration: context.motion(Motion.base),
        curve: Motion.enter,
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? fill : p.surface,
          shape: BoxShape.circle,
        ),
        child: Icon(
          mark == AttendanceMark.present
              ? Symbols.check_rounded
              : mark == AttendanceMark.absent
              ? Symbols.close_rounded
              : mark.icon,
          size: 23,
          weight: selected ? 700 : 500,
          color: selected ? ink : p.inkFaint,
        ),
      ),
    );
  }
}
