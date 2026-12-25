import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/child_switch.dart';
import '../../app/nav.dart';
import '../../app/pdf.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'exam_facts.dart';
import 'folded_paper.dart';
import 'report_pdf.dart';
import 'report_sheet.dart';

/// A student's results for one exam, as the letter the school would send home.
class ReportCardPage extends StatefulWidget {
  const ReportCardPage({super.key, this.link});

  /// What a link asked for: `<exam>`, or `<exam>/<student>` when it is about one
  /// child. Null opens the latest.
  final String? link;

  @override
  State<ReportCardPage> createState() => _ReportCardPageState();
}

class _ReportCardPageState extends State<ReportCardPage> {
  late String? _picked = widget.link?.split('/').first;

  Future<bool> _share(ReportCardData data) {
    final fmt = context.fmt;
    final name = '${data.student.name} ${data.exam.name} report'
        .toLowerCase()
        .replaceAll(RegExp('[^a-z0-9]+'), '-');
    return SchoolPdf.share(
      context,
      '$name.pdf',
      (_) => buildReportPdf(data, fmt),
    );
  }

  @override
  Widget build(BuildContext context) {
    final student = widget.link?.split('/').elementAtOrNull(1);
    final exam = _picked;
    final store = context.read<ExamStore>();
    return StudentScope(
      id: student,
      // That results are out is about whoever has some.
      where: student != null || exam == null
          ? null
          : (c) => store.overall(c.id, exam) != null,
      title: Feature.reportCard.title,
      otherwise: student != null
          ? null
          : (context) =>
                _page(context, context.watch<SessionStore>().focusStudent),
      builder: _page,
    );
  }

  Widget _page(BuildContext context, Student student) {
    final store = context.watch<ExamStore>();
    final ready = [
      for (final e in store.published.reversed)
        if (store.overall(student.id, e.id) != null) e,
    ];
    final exam = _picked == null
        ? ready.firstOrNull
        : ready.where((e) => e.id == _picked).firstOrNull;
    final data = exam == null
        ? null
        : ReportCardData.of(context, student, exam);
    return PageFrame(
      title: Feature.reportCard.title,
      bottom: data == null
          ? null
          : AppButton(
              'Share as PDF',
              icon: Symbols.ios_share_rounded,
              wide: true,
              task: () => _share(data),
            ),
      children: [
        const ChildSwitch(),
        if (data == null)
          ChildSlide(student, child: _missing(store, ready))
        else ...[
          if (ready.length > 1)
            ChildSlide(
              student,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: Choices<String>(
                  options: [for (final e in ready) (e.id, e.name)],
                  value: exam!.id,
                  onChanged: (id) => setState(() => _picked = id),
                ),
              ),
            ),
          // Another child's letter comes in its own way: this one folds up, and
          // theirs opens.
          FoldedPaper<(String, String)>(
            value: (student.id, exam!.id),
            cover: (v) => _cover(v),
            builder: (context, v, open) => ReportSheet(_data(v), open: open),
          ),
        ],
      ],
    );
  }

  /// The paper can still hold the last student or exam while it folds up.
  ReportCardData _data((String, String) of) => ReportCardData.of(
    context,
    context.read<DirectoryStore>().student(of.$1),
    context.read<ExamStore>().exam(of.$2),
  );

  LetterCover _cover((String, String) of) {
    final data = _data(of);
    return (
      from: data.school.name,
      title: '${data.exam.name}, ${data.exam.span(context.fmt)}',
      to: data.student.name,
      detail: data.schoolClass.label,
    );
  }

  Widget _missing(ExamStore store, List<Exam> ready) {
    final asked = store.exams.where((e) => e.id == _picked).firstOrNull;
    final latest = ready.isEmpty ? null : 'See the latest report';
    void open() => setState(() => _picked = null);
    return switch (asked) {
      null when _picked == null => const EmptyState(
        title: 'No report yet',
        message: 'It arrives here when the first exam results are released.',
      ),
      null => EmptyState(
        title: 'Report not found',
        message: 'This exam may have been removed.',
        moment: 1.25,
        action: latest,
        onAction: open,
      ),
      Exam(published: false) => EmptyState(
        title: '${asked.name} is not out yet',
        message: 'You will be told when the results are released.',
        action: latest,
        onAction: open,
      ),
      _ => EmptyState(
        title: 'No marks for ${asked.name}',
        message: 'Nothing was recorded for this exam.',
        action: latest,
        onAction: open,
      ),
    };
  }
}
