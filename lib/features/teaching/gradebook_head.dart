import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'gradebook_parts.dart';

/// Which exam, then which class.
class PaperPicker extends StatelessWidget {
  const PaperPicker({
    super.key,
    required this.papers,
    required this.paper,
    required this.isDone,
    required this.onPick,
  });

  final List<ExamPaper> papers;
  final ExamPaper paper;

  /// Whether every mark for a paper is in.
  final bool Function(ExamPaper) isDone;
  final ValueChanged<ExamPaper> onPick;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final store = context.watch<ExamStore>();
    final exams = [
      for (final e in store.exams)
        if (papers.any((x) => x.examId == e.id)) e,
    ];
    final exam = store.exam(paper.examId);
    final beside = papers.where((x) => x.examId == exam.id).toList()
      ..sort((a, b) => a.classId.compareTo(b.classId));
    // Name the subject only when this teacher has more than one.
    final subjects = {for (final x in papers) x.subjectId};
    String name(ExamPaper x) => subjects.length == 1
        ? x.classId
        : '${x.classId} ${DirectoryStore.subject(x.subjectId).name}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PickerField(
          label: 'Exam',
          value: exam.name,
          onTap: () async {
            final picked = await pickOne<Exam>(
              context,
              title: 'Choose an exam',
              options: exams.reversed.toList(),
              selected: exam,
              label: (e) => e.name,
              detail: (e) =>
                  '${fmt.shortDate(e.startsOn)} to ${fmt.shortDate(e.endsOn)}, '
                  '${e.published ? 'released' : 'not released'}',
            );
            if (picked == null || picked.id == exam.id) return;
            final same = papers.where((x) => x.examId == picked.id);
            onPick(
              same.firstWhere(
                (x) =>
                    x.classId == paper.classId &&
                    x.subjectId == paper.subjectId,
                orElse: () => same.first,
              ),
            );
          },
        ),
        const SizedBox(height: 12),
        Choices(
          wrap: true,
          options: [for (final x in beside) (x.id, name(x))],
          icons: {
            for (final x in beside)
              if (isDone(x)) x.id: Symbols.check_rounded,
          },
          value: paper.id,
          onChanged: (id) => onPick(beside.firstWhere((x) => x.id == id)),
        ),
      ],
    );
  }
}

/// What the marks of a paper come to. The room for it opens and closes, so the
/// class below never jumps.
class MarksSoFar extends StatefulWidget {
  const MarksSoFar({
    super.key,
    required this.paper,
    required this.marks,
    required this.average,
    required this.left,
    required this.released,
    required this.typing,
  });

  final ExamPaper paper;
  final List<double> marks;
  final double? average;
  final int left;

  /// Whether students and parents can see the marks.
  final bool released;

  /// Whether the keypad is up.
  final bool typing;

  @override
  State<MarksSoFar> createState() => _MarksSoFarState();
}

class _MarksSoFarState extends State<MarksSoFar> {
  /// Whether the average and the chart are out.
  late bool _open = widget.marks.isNotEmpty;

  /// What the chart is about. For a class without marks it stays as it was,
  /// and folds away.
  late MarksSoFar _charted = widget;

  /// How many times the bars have had to grow.
  int _grown = 0;

  @override
  void didUpdateWidget(MarksSoFar old) {
    super.didUpdateWidget(old);
    final was = _open;
    // The first marks of a class wait for the keypad to go. The chart would
    // push the row that is being filled in down the page.
    if (!widget.typing) _open = widget.marks.isNotEmpty;
    if (!_open) return;
    if (!was || widget.paper.id != old.paper.id) _grown++;
    _charted = widget;
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Resize(
        child: MarksSummary(
          average: _open ? widget.average : null,
          marked: widget.marks.length,
          left: widget.left,
        ),
      ),
      Unfold(
        open: widget.released,
        child: Padding(
          padding: const EdgeInsets.only(top: 18),
          child: Note(
            'Released. Students and parents can see these marks, so '
            'changing one asks first.'
            '${widget.left > 0 ? ' A mark you add goes to them at once.' : ''}',
            icon: Symbols.visibility_rounded,
          ),
        ),
      ),
      Unfold(
        open: _open,
        child: Padding(
          padding: const EdgeInsets.only(top: 26),
          child: MarkSpread(
            marks: _charted.marks,
            maxMarks: _charted.paper.maxMarks,
            grown: _grown,
          ),
        ),
      ),
    ],
  );
}

/// The class average, and how far through the pile this is.
class MarksSummary extends StatelessWidget {
  const MarksSummary({
    super.key,
    required this.average,
    required this.marked,
    required this.left,
  });

  final double? average;
  final int marked;
  final int left;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    Widget figure(String value, String label) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Odometer(value, style: type.figure),
        Text(label, style: type.small),
      ],
    );
    final facts = [
      if (average != null)
        figure(
          average!.toStringAsFixed(1),
          'average of ${Fmt.count(marked, 'mark')}',
        ),
      left == 0
          ? Row(
              children: [
                const DrawnTick(size: 34, width: 4),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('Everyone has a mark', style: type.heading),
                ),
              ],
            )
          : figure('$left', 'left to mark'),
    ];
    final beside =
        MediaQuery.widthOf(context) /
            MediaQuery.textScalerOf(context).scale(1) >
        280;
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Swap(
        value: average != null,
        alignment: AlignmentDirectional.topStart,
        child: beside
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 16,
                children: [for (final f in facts) Expanded(child: f)],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 14,
                children: facts,
              ),
      ),
    );
  }
}

/// Where the keypad was, once the last mark has gone in.
class AllMarked extends StatelessWidget {
  const AllMarked(this.count, {super.key});

  final int count;

  @override
  Widget build(BuildContext context) => Reveal(
    from: const Offset(0, 40),
    child: Row(
      children: [
        const DrawnTick(size: 38, width: 4.5),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('All $count marks are in', style: context.type.heading),
              Text(
                'Families see them once results are released.',
                style: context.type.small,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
