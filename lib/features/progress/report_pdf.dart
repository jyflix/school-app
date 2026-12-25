import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../app/pdf.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'exam_facts.dart';
import 'fit.dart';
import 'report_sheet.dart';

/// The report card as an A4 page, ready to print and sign.
Future<Uint8List> buildReportPdf(ReportCardData data, Fmt fmt) async {
  final theme = await SchoolPdf.theme();
  final head = await SchoolPdf.headFont();
  final title = '${data.exam.name}, ${data.student.name}';
  final doc = pw.Document(title: title, author: data.school.name)
    ..addPage(
      pw.Page(
        pageTheme: theme,
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            SchoolPdf.letterhead(data.school, head),
            pw.Text(
              'Report card',
              style: pw.TextStyle(font: head, fontSize: 28),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              '${data.exam.name}, ${data.exam.span(fmt)}',
              style: const pw.TextStyle(color: SchoolPdf.soft, fontSize: 12),
            ),
            pw.SizedBox(height: 22),
            pw.Row(
              children: [
                _fact('Student', data.student.name, flex: 3),
                _fact('Class', data.schoolClass.label, flex: 2),
                if (data.roll case final roll?)
                  _fact('Roll number', '$roll', flex: 2),
                if (data.teacher case final teacher?)
                  _fact('Class teacher', teacher, flex: 3),
              ],
            ),
            pw.SizedBox(height: 24),
            _table(data),
            if (data.unmarked.isNotEmpty)
              pw.Padding(
                padding: const pw.EdgeInsets.only(top: 8),
                child: pw.Text(
                  'No mark yet: ${Fmt.list(data.unmarked)}.',
                  style: const pw.TextStyle(color: SchoolPdf.soft),
                ),
              ),
            pw.SizedBox(height: 26),
            _overall(data, head),
            pw.Spacer(),
            pw.Row(
              children: [
                if (data.teacher case final teacher?)
                  _signature('Class teacher', teacher)
                else
                  pw.Spacer(),
                pw.SizedBox(width: 48),
                _signature('Principal', data.principal ?? ''),
              ],
            ),
            pw.SizedBox(height: 26),
            pw.Text(
              'Printed ${fmt.longDate(fmt.now)}. ${data.school.term}.',
              style: const pw.TextStyle(color: SchoolPdf.soft, fontSize: 9),
            ),
          ],
        ),
      ),
    );
  return doc.save();
}

pw.Widget _fact(String label, String value, {required int flex}) => pw.Expanded(
  flex: flex,
  child: pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Text(
        label,
        style: const pw.TextStyle(color: SchoolPdf.soft, fontSize: 9),
      ),
      pw.SizedBox(height: 2),
      pw.Text(value, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
    ],
  ),
);

pw.Widget _table(ReportCardData data) {
  const pad = pw.EdgeInsets.symmetric(vertical: 8.5);
  final bold = pw.TextStyle(fontWeight: pw.FontWeight.bold);
  pw.Widget cell(
    String text, {
    pw.TextStyle? style,
    pw.TextAlign align = pw.TextAlign.right,
  }) => pw.Padding(
    padding: pad,
    child: pw.Text(text, style: style, textAlign: align),
  );
  const rule = pw.BorderSide(color: SchoolPdf.line);
  const quiet = pw.TextStyle(color: SchoolPdf.soft, fontSize: 9);
  return pw.Table(
    columnWidths: const {
      0: pw.FlexColumnWidth(3),
      1: pw.FlexColumnWidth(4),
      2: pw.FlexColumnWidth(1.6),
      3: pw.FlexColumnWidth(1.4),
      4: pw.FlexColumnWidth(2.2),
      5: pw.FlexColumnWidth(1.9),
    },
    defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
    children: [
      pw.TableRow(
        decoration: const pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: SchoolPdf.ink)),
        ),
        children: [
          cell('Subject', style: quiet, align: pw.TextAlign.left),
          cell('', style: quiet),
          cell('Score', style: quiet),
          cell('Grade', style: quiet),
          cell('Class average', style: quiet),
          cell('Place', style: quiet),
        ],
      ),
      for (final l in data.lines)
        pw.TableRow(
          decoration: const pw.BoxDecoration(border: pw.Border(bottom: rule)),
          children: [
            cell(
              DirectoryStore.subject(l.paper.subjectId).name,
              style: bold,
              align: pw.TextAlign.left,
            ),
            _bar(l),
            cell(
              l.paper.maxMarks == 100
                  ? Fmt.score(l.score)
                  : '${Fmt.score(l.score)}/${l.paper.maxMarks}',
              style: bold,
            ),
            cell(l.grade, style: bold),
            cell('${l.classAverage.round()}'),
            cell('${ordinal(l.rank)} of ${l.outOf}'),
          ],
        ),
    ],
  );
}

/// The same bar as on screen: the score, with a mark at the class average.
pw.Widget _bar(ReportLine l) {
  const width = 118.0, thick = 5.0, tall = 10.0;
  double x(double score) => width * (score / l.paper.maxMarks).clamp(0, 1);
  return pw.Padding(
    padding: const pw.EdgeInsets.only(left: 6),
    child: pw.SizedBox(
      width: width,
      height: tall,
      child: pw.Stack(
        children: [
          for (final (w, color) in [
            (width, SchoolPdf.line),
            (x(l.score), _blue),
          ])
            pw.Positioned(
              top: (tall - thick) / 2,
              child: pw.Container(width: w, height: thick, color: color),
            ),
          pw.Positioned(
            left: x(l.classAverage) - 1.8,
            child: pw.Container(
              width: 3.6,
              height: tall,
              color: PdfColors.white,
              padding: const pw.EdgeInsets.symmetric(horizontal: 1),
              child: pw.Container(color: SchoolPdf.ink),
            ),
          ),
        ],
      ),
    ),
  );
}

const _blue = PdfColor.fromInt(0xFF2A78D6);
final _stamp = PdfColor.fromInt(stampInk.toARGB32());

pw.Widget _overall(ReportCardData data, pw.Font head) => pw.Row(
  children: [
    pw.Expanded(
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Overall',
            style: const pw.TextStyle(color: SchoolPdf.soft, fontSize: 9),
          ),
          pw.Text(
            '${data.overall.round()}%',
            style: pw.TextStyle(font: head, fontSize: 40),
          ),
          pw.Text(
            'Class average ${data.classOverall.round()}%',
            style: const pw.TextStyle(color: SchoolPdf.soft),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            'The upright mark on each bar is the class average.',
            style: const pw.TextStyle(color: SchoolPdf.soft, fontSize: 9),
          ),
        ],
      ),
    ),
    pw.Transform.rotateBox(
      angle: .12,
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: _stamp, width: 3),
          borderRadius: pw.BorderRadius.circular(9),
        ),
        child: pw.Column(
          children: [
            pw.Text(
              gradeFor(data.overall),
              style: pw.TextStyle(font: head, fontSize: 34, color: _stamp),
            ),
            pw.Text(
              'OVERALL',
              style: pw.TextStyle(
                fontSize: 9,
                color: _stamp,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    ),
    pw.SizedBox(width: 10),
  ],
);

pw.Widget _signature(String role, String name) => pw.Expanded(
  child: pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Container(
        height: 34,
        decoration: const pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: SchoolPdf.soft)),
        ),
      ),
      pw.SizedBox(height: 5),
      pw.Text(name, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
      pw.Text(
        role,
        style: const pw.TextStyle(color: SchoolPdf.soft, fontSize: 9),
      ),
    ],
  ),
);
