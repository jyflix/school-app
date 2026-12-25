import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'ask_row.dart';
import 'exam_facts.dart';

/// Teachers with marks still to enter, and a way to ask each of them.
class StillMarking extends StatefulWidget {
  const StillMarking(this.papers, {super.key});

  /// Papers with marks missing.
  final List<Marking> papers;

  @override
  State<StillMarking> createState() => _StillMarkingState();
}

class _StillMarkingState extends State<StillMarking> {
  static const _few = 3;
  bool _all = false;

  /// `Science for 5A, 5B and 6A`, and the same for any other subject.
  static String _bySubject(List<Marking> papers) {
    final classes = <String, List<String>>{};
    for (final m in papers) {
      classes
          .putIfAbsent(DirectoryStore.subject(m.paper.subjectId).name, () => [])
          .add(m.paper.classId);
    }
    return [
      for (final MapEntry(key: name, value: ids) in classes.entries)
        '$name for ${Fmt.list(ids..sort())}',
    ].join('. ');
  }

  @override
  Widget build(BuildContext context) {
    final timetable = context.watch<TimetableStore>();
    final directory = context.watch<DirectoryStore>();
    final left = <String?, List<Marking>>{};
    for (final m in widget.papers) {
      final teacher = timetable.teacherFor(m.paper.classId, m.paper.subjectId);
      left.putIfAbsent(teacher, () => []).add(m);
    }
    final teachers = left.entries.toList()
      ..sort((a, b) => b.value.length.compareTo(a.value.length));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Rows.folding(
          indent: 58,
          children: [
            for (final MapEntry(key: id, value: papers)
                in _all ? teachers : teachers.take(_few))
              if (directory.find(id) case final gone? when !gone.active)
                RowTile(
                  key: ValueKey(id),
                  leading: Avatar(gone),
                  title: '${gone.displayName} has left',
                  subtitle:
                      '${_bySubject(papers)}. Give the lessons to someone else.',
                  maxSubtitleLines: 4,
                  onTap: () => context.open(Feature.timetable, arg: gone.id),
                )
              else
                AskRow(
                  key: ValueKey(id ?? 'nobody'),
                  person: directory.find(id),
                  title: directory.find(id)?.displayName ?? 'No teacher',
                  subtitle: _bySubject(papers),
                ),
          ],
        ),
        if (teachers.length > _few)
          AppButton(
            _all ? 'Show fewer' : 'Show all ${teachers.length} teachers',
            small: true,
            kind: ButtonKind.plain,
            onPressed: () => setState(() => _all = !_all),
          ),
      ],
    );
  }
}
