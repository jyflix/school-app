import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/due_tag.dart';
import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'helpers.dart';
import 'merit_grid.dart';

/// The latest released exam, subject by subject.
class ResultsSection extends StatelessWidget {
  const ResultsSection(this.student, {super.key});

  final Student student;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<ExamStore>();
    final exam = store.published
        .where((e) => store.report(student.id, e.id).isNotEmpty)
        .lastOrNull;
    if (exam == null) return const SizedBox.shrink();
    final lines = store.report(student.id, exam.id)
      ..sort((a, b) => b.percent.compareTo(a.percent));
    final names = [
      for (final l in lines) DirectoryStore.subject(l.paper.subjectId).name,
    ];
    String percent(double v) => '${v.round()}%';
    return Padding(
      padding: const EdgeInsets.only(top: 34),
      child: ChartFrame(
        title: 'Latest results',
        subtitle:
            '${exam.name}, ${percent(store.overall(student.id, exam.id) ?? 0)} '
            'overall',
        labels: names,
        series: [
          ChartSeries('Score', [for (final l in lines) l.percent]),
        ],
        format: percent,
        child: RankedBars(
          items: [for (final (i, l) in lines.indexed) (names[i], l.percent)],
          max: 100,
          color: context.colors.accent,
          format: percent,
        ),
      ),
    );
  }
}

/// Work this student still has to hand in, overdue first.
class HomeworkSection extends StatelessWidget {
  const HomeworkSection(this.student, {super.key});

  final Student student;

  static const _show = 5;

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().me;
    final store = context.watch<HomeworkStore>();
    final directory = context.watch<DirectoryStore>();
    context.watch<TimetableStore>();
    final open = store.openFor(student.id);
    final late = open
        .where((h) => store.statusFor(h, student.id) == HomeworkStatus.overdue)
        .length;
    return Section(
      title: 'Homework to hand in',
      child: open.isEmpty
          ? Row(
              children: [
                const DrawnTick(size: 30, width: 3.5),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Everything set so far is handed in.',
                    style: context.type.small,
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (late > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '$late overdue, ${open.length - late} still to come',
                      style: context.type.small,
                    ),
                  ),
                Rows(
                  indent: 58,
                  children: [
                    for (final h in open.take(_show))
                      RowTile(
                        leading: SubjectMark(h.subjectId),
                        title: h.title,
                        subtitle: directory.nameOf(
                          store.teacherOf(h) ?? h.teacherId,
                        ),
                        trailing: DueTag(h.dueOn),
                        onTap: store.teacherOf(h) == me.id
                            ? () => context.open(Feature.homework, arg: h.id)
                            : null,
                      ),
                  ],
                ),
                if (open.length > _show)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'And ${open.length - _show} more, due later.',
                      style: context.type.small,
                    ),
                  ),
              ],
            ),
    );
  }
}

/// Merit points and what the last few were for.
class MeritsSection extends StatelessWidget {
  const MeritsSection(this.student, {super.key, required this.canGive});

  final Student student;

  /// Adds a link to give some.
  final bool canGive;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final p = context.colors;
    final store = context.watch<RecognitionStore>();
    final directory = context.watch<DirectoryStore>();
    final merits = store.meritsFor(student.id);
    final give = canGive
        ? () => context.open(Feature.merits, arg: student.id)
        : null;
    if (merits.isEmpty) {
      return Section(
        title: 'Merits',
        action: canGive ? 'Give' : null,
        onAction: give,
        child: Row(
          children: [
            Icon(Symbols.star_rounded, size: 32, color: p.inkFaint),
            const SizedBox(width: 12),
            Expanded(child: Text('None yet this term.', style: type.small)),
          ],
        ),
      );
    }
    return Section(
      title: 'Merits',
      action: canGive ? 'Give' : null,
      onAction: give,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              MeritStar(color: student.house.color, size: 44),
              const SizedBox(width: 8),
              Odometer('${store.pointsOf(student.id)}', style: type.figure),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'points for ${student.house.label}',
                  style: type.small,
                ),
              ),
            ],
          ),
          for (final m in merits.take(3))
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: MergeSemantics(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: MediaQuery.textScalerOf(context).scale(40),
                      child: Text(
                        m.points > 0 ? '+${m.points}' : '\u2212${-m.points}',
                        style: type.number.copyWith(
                          color: m.points > 0 ? p.ink : p.inkSoft,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(m.reason, style: type.body),
                          Text(
                            '${directory.nameOf(m.givenBy)}, '
                            '${whenInline(context, m.at)}',
                            style: type.small,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
