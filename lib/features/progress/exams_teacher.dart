import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../app/subject_tile.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'exam_facts.dart';
import 'fit.dart';
import 'steady.dart';

/// A teacher's papers, leading with the marks still to enter.
class TeacherExams extends StatelessWidget {
  const TeacherExams({super.key});

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().me;
    final store = context.watch<ExamStore>();
    final today = context.select((SchoolClock c) => c.today);
    final load = context.watch<TimetableStore>().teachingLoad(me.id).toSet();
    final exams = [
      for (final e in store.exams)
        if ([
              for (final p in store.papers(examId: e.id))
                if (load.contains((classId: p.classId, subjectId: p.subjectId)))
                  store.marking(p),
            ]
            case final papers when papers.isNotEmpty)
          (exam: e, papers: papers),
    ];
    if (exams.isEmpty) {
      return PageFrame(
        title: Feature.exams.title,
        children: const [
          EmptyState(
            title: 'No papers for you',
            message: 'When exams are set for your classes, they show up here.',
          ),
        ],
      );
    }
    // A paper can be marked from the day it is sat, and stays here until the
    // marks are in, even when the results have gone out before that.
    bool sat(Marking m) => !dayOf(m.paper.startsAt).isAfter(today);
    final toMark = [
      for (final (:exam, :papers) in exams)
        if ([
              for (final m in papers)
                if (!exam.published || sat(m) && store.needsMarks(m.paper)) m,
            ]
            case final open when open.any(sat))
          (exam: exam, papers: open),
    ];
    final coming = [
      for (final e in exams)
        if (!e.exam.published && !e.papers.any(sat)) e,
    ];
    final left = [
      for (final e in toMark)
        for (final m in e.papers)
          if (sat(m)) m.left,
    ].fold(0, (sum, n) => sum + n);
    final released = exams.reversed.where((e) => e.exam.published);
    return PageFrame(
      title: Feature.exams.title,
      children: steady(context, [
        _Lead(left: left, sat: toMark.isNotEmpty, more: coming.isNotEmpty),
        for (final (:exam, :papers) in toMark)
          Section(
            title: exam.name,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (exam.published)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      'The results are out, so a mark goes to the family as '
                      'soon as you enter it.',
                      style: context.type.small,
                    ),
                  ),
                Rows(
                  indent: 58,
                  children: [for (final m in papers) _ToMark(m)],
                ),
              ],
            ),
          ),
        for (final (:exam, :papers) in coming)
          Section(
            title: exam.name,
            child: _Coming([for (final m in papers) m.paper]),
          ),
        if (released.isNotEmpty)
          Section(
            title: 'Released',
            child: Rows(
              children: [
                for (final (i, (:exam, :papers)) in released.indexed)
                  _Released(
                    key: ValueKey(exam.id),
                    exam: exam,
                    papers: [for (final m in papers) m.paper],
                    open: i == 0,
                  ),
              ],
            ),
          ),
      ]),
    );
  }
}

String _title(ExamPaper p) =>
    '${DirectoryStore.subject(p.subjectId).name}, ${p.classId}';

void _gradebook(BuildContext context, ExamPaper paper) =>
    context.open(Feature.gradebook, arg: paper.id);

class _Lead extends StatelessWidget {
  const _Lead({required this.left, required this.sat, required this.more});

  final int left;

  /// Whether any of their papers are waiting to be released.
  final bool sat;

  /// Whether any are still to be sat.
  final bool more;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    if (left == 0) {
      return Note(
        sat
            ? 'Every mark is in. The school office releases the results.'
            : 'Nothing to mark.${more ? ' Your next papers are below.' : ''}',
        icon: Symbols.check_circle_rounded,
        tone: Tone.good,
      );
    }
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CountUp(
            left,
            style: type.figure.copyWith(fontSize: 72, height: 1.05),
          ),
          Text(
            left == 1 ? 'mark still to enter' : 'marks still to enter',
            style: type.body,
          ),
        ],
      ),
    );
  }
}

/// A class as a tile in its subject's colour. Most teachers have one subject
/// and several classes, so the class is what tells papers apart.
class _ClassTile extends StatelessWidget {
  const _ClassTile(this.paper);

  final ExamPaper paper;

  @override
  Widget build(BuildContext context) {
    final tile = tileLook(paper.subjectId);
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: tile.fill,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        paper.classId,
        textScaler: TextScaler.noScaling,
        style: context.type.heading.copyWith(color: tile.ink),
      ),
    );
  }
}

class _ToMark extends StatelessWidget {
  const _ToMark(this.marking);

  final Marking marking;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final (:paper, :done, :of) = marking;
    return Pressable(
      onTap: () => _gradebook(context, paper),
      dip: .985,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            ExcludeSemantics(child: _ClassTile(paper)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(_title(paper), style: type.row),
                  Text(
                    marking.complete
                        ? 'All ${Fmt.count(of, 'mark')} in'
                        : '$done of ${Fmt.count(of, 'mark')} in',
                    style: type.small,
                  ),
                  const SizedBox(height: 8),
                  ExcludeSemantics(
                    child: _Scripts(done: done, of: of),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            if (marking.complete)
              Icon(
                Symbols.check_circle_rounded,
                size: 24,
                fill: 1,
                color: p.goodText,
              )
            else
              Icon(Symbols.chevron_right_rounded, size: 22, color: p.inkFaint),
          ],
        ),
      ),
    );
  }
}

/// Every student's script laid side by side. Marked ones are filled in.
class _Scripts extends StatelessWidget {
  const _Scripts({required this.done, required this.of});

  final int done;
  final int of;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: done.toDouble()),
    duration: context.motion(Motion.scene),
    curve: Motion.enter,
    builder: (context, marked, _) => CustomPaint(
      size: const Size(double.infinity, 17),
      painter: _ScriptPainter(
        marked: marked,
        of: of,
        fill: context.colors.accent,
        edge: context.colors.inkFaint,
      ),
    ),
  );
}

class _ScriptPainter extends CustomPainter {
  const _ScriptPainter({
    required this.marked,
    required this.of,
    required this.fill,
    required this.edge,
  });

  final double marked;
  final int of;
  final Color fill;
  final Color edge;

  @override
  void paint(Canvas canvas, Size size) {
    if (of == 0) return;
    final step = math.min(16.0, size.width / of);
    final wide = step * .74;
    for (var i = 0; i < of; i++) {
      final sheet = RRect.fromRectAndRadius(
        Rect.fromLTWH(i * step + .6, .6, wide, size.height - 1.2),
        const Radius.circular(2.2),
      );
      final on = (marked - i).clamp(0.0, 1.0);
      if (on < 1) {
        canvas.drawRRect(
          sheet,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = edge.withValues(alpha: .75),
        );
      }
      if (on > 0) {
        canvas.drawRRect(sheet, Paint()..color = fill.withValues(alpha: on));
      }
    }
  }

  @override
  bool shouldRepaint(_ScriptPainter old) =>
      old.marked != marked || old.of != of || old.fill != fill;
}

/// Papers still to be sat. Classes that sit the same paper at the same time
/// share a heading, with their rooms below.
class _Coming extends StatelessWidget {
  const _Coming(this.papers);

  final List<ExamPaper> papers;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final type = context.type;
    final sittings = <(DateTime, String, int), List<ExamPaper>>{};
    for (final p in papers) {
      sittings
          .putIfAbsent((p.startsAt, p.subjectId, p.minutes), () => [])
          .add(p);
    }
    return Rows(
      children: [
        for (final MapEntry(key: (at, subject, minutes), value: list)
            in sittings.entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(DirectoryStore.subject(subject).name, style: type.row),
                Text(
                  '${fmt.weekday(at)}, ${glue(fmt.time(at))}, '
                  '${glue(Fmt.minutes(minutes))}',
                  style: type.small,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 20,
                  runSpacing: 10,
                  children: [
                    for (final p in list)
                      Pressable(
                        onTap: () => _gradebook(context, p),
                        label: '${p.classId}, ${p.room}',
                        excludeChildSemantics: true,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _ClassTile(p),
                            const SizedBox(width: 9),
                            Text(p.room, style: type.small),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// How a teacher's classes did in one exam, folded away for older ones.
class _Released extends StatefulWidget {
  const _Released({
    super.key,
    required this.exam,
    required this.papers,
    required this.open,
  });

  final Exam exam;
  final List<ExamPaper> papers;
  final bool open;

  @override
  State<_Released> createState() => _ReleasedState();
}

class _ReleasedState extends State<_Released> {
  late bool _open = widget.open;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final store = context.watch<ExamStore>();
    final papers = widget.papers;
    final marked = [
      for (final p in papers)
        if (store.average(p.id) case final double average) (p, average),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Pressable(
          onTap: () => setState(() => _open = !_open),
          dip: .985,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.exam.name, style: type.row),
                      Text('Class averages', style: type.small),
                    ],
                  ),
                ),
                AnimatedRotation(
                  turns: _open ? .5 : 0,
                  duration: context.motion(Motion.base),
                  curve: Motion.enter,
                  child: Icon(
                    Symbols.expand_more_rounded,
                    color: context.colors.inkFaint,
                  ),
                ),
              ],
            ),
          ),
        ),
        Unfold(
          open: _open,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(
              children: [
                RankedBars(
                  items: [
                    for (final (paper, average) in marked)
                      (_title(paper), average / paper.maxMarks),
                  ],
                  max: 1,
                  format: Fmt.percent,
                  onTap: (i) => _gradebook(context, marked[i].$1),
                ),
                for (final p in papers)
                  if (store.average(p.id) == null)
                    Pressable(
                      onTap: () => _gradebook(context, p),
                      dip: .985,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                _title(p),
                                style: type.small.copyWith(
                                  color: context.colors.ink,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text('No marks yet', style: type.small),
                          ],
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
