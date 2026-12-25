import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'helpers.dart';

/// What this person has given lately. Points given to several students at once
/// are one line.
class MeritLog extends StatelessWidget {
  const MeritLog({super.key});

  static const _show = 10;

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().me;
    final directory = context.watch<DirectoryStore>();
    final given = context.watch<RecognitionStore>().givenBy(me.id);
    final together = <(String, int, DateTime), List<Merit>>{};
    for (final m in given) {
      final minute = m.at.copyWith(second: 0, millisecond: 0, microsecond: 0);
      (together[(m.reason, m.points, minute)] ??= []).add(m);
    }
    return Section(
      title: 'Given lately',
      child: together.isEmpty
          ? const EmptyState(
              title: 'Nothing yet',
              message: 'What you give is listed here, newest first.',
              compact: true,
            )
          : Rows.folding(
              indent: 58,
              children: [
                for (final MapEntry(key: once, value: batch)
                    in together.entries.take(_show))
                  _LogRow(
                    key: ValueKey(once),
                    batch.first,
                    students: [
                      for (final m in batch.reversed)
                        if (directory.find(m.studentId) case final Student s) s,
                    ],
                  ),
              ],
            ),
    );
  }
}

class _LogRow extends StatelessWidget {
  const _LogRow(this.merit, {super.key, required this.students});

  final Merit merit;
  final List<Student> students;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final one = students.length == 1;
    final points = merit.points;
    return RowTile(
      leading: SizedBox.square(
        dimension: 44,
        child: one
            ? Avatar(students.first)
            : Center(child: AvatarStack(students, size: 27, max: 2)),
      ),
      title: switch (students) {
        [] => 'Someone who has left',
        [final s] => s.name,
        [final a, final b, final c] => Fmt.list([
          for (final s in [a, b, c]) s.firstName,
        ]),
        _ => Fmt.list([
          for (final s in students.take(2)) s.firstName,
          if (students.length > 2) '${students.length - 2} more',
        ]),
      },
      subtitle: '${merit.reason}, ${whenInline(context, merit.at)}',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            points > 0 ? '+$points' : '\u2212${-points}',
            style: context.type.number.copyWith(
              color: points > 0 ? p.ink : p.inkSoft,
            ),
          ),
        ],
      ),
      onTap: one
          ? () => context.open(Feature.studentProfile, arg: students.first.id)
          : null,
    );
  }
}
