import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'exam_facts.dart';

/// Every paper of an exam as one square: classes down the side, subjects along
/// the top. A square fills from the bottom as marks come in, and gets a tick
/// when they are all there.
class MarkingBoard extends StatelessWidget {
  const MarkingBoard(this.papers, {super.key});

  final List<Marking> papers;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final directory = context.watch<DirectoryStore>();
    final classes = [
      for (final c in directory.classes)
        if (papers.any((m) => m.paper.classId == c.id)) c.id,
    ];
    final subjects = [
      for (final s in DirectoryStore.subjects)
        if (papers.any((m) => m.paper.subjectId == s.id)) s.id,
    ];
    final cells = {
      for (final m in papers) (m.paper.classId, m.paper.subjectId): m,
    };
    final done = papers.where((m) => m.complete).length;
    return Semantics(
      label:
          '$done of ${papers.length} papers marked. '
          '${[for (final c in classes) _spoken(c)].join('. ')}',
      excludeSemantics: true,
      child: Column(
        children: [
          Row(
            children: [
              const SizedBox(width: 38),
              for (final s in subjects)
                Expanded(
                  child: Icon(
                    SubjectLook.of(s).icon,
                    size: 19,
                    fill: 1,
                    color: p.inkSoft,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          for (final (row, c) in classes.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(
                children: [
                  SizedBox(
                    width: 38,
                    child: Text(
                      c,
                      textScaler: MediaQuery.textScalerOf(context)
                          .clamp(maxScaleFactor: 1.25),
                      style: type.number.copyWith(fontSize: 15),
                    ),
                  ),
                  for (final (column, s) in subjects.indexed)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2.5),
                        child: _Cell(cells[(c, s)], order: row + column),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _spoken(String classId) {
    final mine = papers.where((m) => m.paper.classId == classId);
    return '$classId, ${mine.where((m) => m.complete).length} of '
        '${mine.length}';
  }
}

class _Cell extends StatelessWidget {
  const _Cell(this.marking, {required this.order});

  /// Null when this class does not sit the subject.
  final Marking? marking;

  /// Squares fill in a wave from the top corner.
  final int order;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final marking = this.marking;
    if (marking == null) return const SizedBox(height: 34);
    final whole = marking.complete;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: marking.share),
      duration: context.motion(Motion.slow + Motion.stagger * order),
      curve: Interval(order / (order + 9), 1, curve: Motion.enter),
      builder: (context, v, child) => Container(
        height: 34,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: p.ink.withValues(alpha: p.isDark ? .1 : .055),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Align(
              alignment: Alignment.bottomCenter,
              child: FractionallySizedBox(
                widthFactor: 1,
                heightFactor: v.clamp(0, 1),
                child: ColoredBox(color: whole ? p.tint(p.good, .24) : p.wash),
              ),
            ),
            if (whole)
              Opacity(
                opacity: v.clamp(0, 1),
                child: Icon(
                  Symbols.check_rounded,
                  size: 19,
                  weight: 700,
                  color: p.goodText,
                ),
              )
            else if (marking.done > 0)
              Text(
                '${marking.done}',
                textScaler: TextScaler.noScaling,
                style: context.type.number.copyWith(fontSize: 13),
              ),
          ],
        ),
      ),
    );
  }
}
