import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'helpers.dart';

/// The foot of the register: the count, who hears about it, and saving.
class RegisterBar extends StatelessWidget {
  const RegisterBar({
    super.key,
    required this.marks,
    required this.told,
    required this.names,
    required this.action,
    required this.onSave,
    this.justSaved = false,
  });

  final Map<String, AttendanceMark> marks;

  /// Whose families will hear about it or, after saving, have heard.
  final List<Student> told;

  /// What to call each student, by id.
  final Map<String, String> names;

  /// What the button says.
  final String action;

  /// Null hides the button, when there is nothing to save.
  final VoidCallback? onSave;
  final bool justSaved;

  @override
  Widget build(BuildContext context) {
    final line = [
      if (justSaved) 'Saved.',
      if (told.isNotEmpty)
        familiesLine(told, names, done: justSaved)
      else if (justSaved)
        'Nobody needed to be told.',
    ].join(' ');
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MarkTally(marks.values),
        Unfold(
          open: line.isNotEmpty,
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              children: [
                if (justSaved) ...[
                  const DrawnTick(size: 18, width: 2.6),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Swap(
                      value: line,
                      child: Text(line, style: context.type.small),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Unfold(
          open: onSave != null,
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: AppButton(action, wide: true, onPressed: onSave),
          ),
        ),
      ],
    );
  }
}

/// `2 families will be told: Kofi and Nina`.
String familiesLine(
  List<Student> told,
  Map<String, String> names, {
  required bool done,
}) {
  // Brothers and sisters in one class share a family.
  final families = {for (final s in told) s.guardianIds.firstOrNull ?? s.id}
      .length;
  final verb = switch ((done, families)) {
    (true, 1) => 'was told',
    (true, _) => 'were told',
    (false, _) => 'will be told',
  };
  final some = [for (final s in told.take(3)) names[s.id]!];
  return '${Fmt.count(families, 'family', 'families')} $verb: '
      '${Fmt.list([...some, if (told.length > 3) '${told.length - 3} more'])}';
}

/// How many are here, late, absent and excused, rolling as marks change.
class MarkTally extends StatelessWidget {
  const MarkTally(this.marks, {super.key});

  final Iterable<AttendanceMark> marks;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    return Wrap(
      spacing: 13,
      runSpacing: 4,
      children: [
        for (final m in AttendanceMark.values)
          if (marks.where((x) => x == m).length case final n
              when n > 0 || m == AttendanceMark.present)
            MergeSemantics(
              child: Row(
                key: ValueKey(m),
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(m.icon, size: 18, fill: 1, color: m.colorIn(p)),
                  const SizedBox(width: 4),
                  Odometer('$n', style: type.number),
                  const SizedBox(width: 3),
                  Text(
                    markWord(m).toLowerCase(),
                    style: type.small.copyWith(color: p.ink),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}
