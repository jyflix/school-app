import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' show BuildContext;
import 'package:pdf/widgets.dart' as pw;
import 'package:provider/provider.dart';

import '../../app/pdf.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'pay_details.dart';
import 'receipt.dart';

/// Opens the share sheet with a receipt as a PDF.
Future<bool> shareReceipt(BuildContext context, Payment payment) {
  final finance = context.read<FinanceStore>();
  final directory = context.read<DirectoryStore>();
  final fmt = context.fmt;
  final bill = finance.invoice(payment.invoiceId)!;
  final student = directory.student(bill.studentId);
  return SchoolPdf.share(
    context,
    'receipt-${payment.id}.pdf',
    (school) => documentPdf(
      school,
      title: 'Receipt',
      subtitle: '${bill.title}, for ${student.name}, ${student.classId}',
      amount: fmt.money(payment.amount),
      facts: [
        ('Receipt number', payment.id),
        (
          'Date',
          '${fmt.longDate(payment.paidAt)}, ${fmt.time(payment.paidAt)}',
        ),
        paidByLine(directory, payment),
        ('Paid by', payment.method.label),
      ],
      lines: [for (final l in bill.lines) (l.label, fmt.money(l.amount))],
      totals: [
        ('Bill total', fmt.money(bill.total)),
        ('This payment', fmt.money(payment.amount)),
        ('Left to pay', fmt.money(leftAfter(finance, payment))),
        if (bill.writtenOff > 0)
          ('Written off later', fmt.money(bill.writtenOff)),
      ],
      footnote: 'Practice receipt from a demo school. No money has moved.',
    ),
  );
}

/// Opens the share sheet with a payslip as a PDF.
Future<bool> sharePayslip(BuildContext context, Staff staff, Payslip slip) {
  final fmt = context.fmt;
  return SchoolPdf.share(
    context,
    'payslip-${dayKey(slip.month).substring(0, 7)}.pdf',
    (school) => documentPdf(
      school,
      title: 'Payslip',
      subtitle: '${staff.name}, ${staff.title}',
      amount: fmt.money(slip.net),
      facts: [
        ('Month', fmt.month(slip.month)),
        ('Paid on', fmt.longDate(slip.paidAt)),
      ],
      lines: [(grossLabel(staff, slip), fmt.money(slip.gross))],
      totals: [
        ('Deductions', fmt.money(-slip.deductions)),
        ('Net pay', fmt.money(slip.net)),
      ],
      footnote: 'Practice payslip from a demo school. No money has moved.',
    ),
  );
}

/// One A4 page: a letterhead, one large amount, facts about it, and a table that
/// adds up. Receipts and payslips are both this.
Future<Uint8List> documentPdf(
  SchoolInfo school, {
  required String title,
  required String subtitle,
  required String amount,
  required List<(String, String)> facts,
  required List<(String, String)> lines,
  required List<(String, String)> totals,
  required String footnote,
}) async {
  final head = await SchoolPdf.headFont();
  final document = pw.Document(title: title, author: school.name);
  pw.Widget row((String, String) item, {bool strong = false}) => pw.Container(
    padding: const pw.EdgeInsets.symmetric(vertical: 7),
    decoration: const pw.BoxDecoration(
      border: pw.Border(bottom: pw.BorderSide(color: SchoolPdf.line)),
    ),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Expanded(
          child: pw.Text(
            item.$1,
            style: pw.TextStyle(
              color: strong ? SchoolPdf.ink : SchoolPdf.soft,
              fontWeight: strong ? pw.FontWeight.bold : null,
            ),
          ),
        ),
        pw.Text(
          item.$2,
          style: pw.TextStyle(fontWeight: strong ? pw.FontWeight.bold : null),
        ),
      ],
    ),
  );
  document.addPage(
    pw.Page(
      pageTheme: await SchoolPdf.theme(),
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          SchoolPdf.letterhead(school, head),
          pw.Text(title, style: pw.TextStyle(font: head, fontSize: 26)),
          pw.SizedBox(height: 4),
          pw.Text(
            subtitle,
            style: const pw.TextStyle(color: SchoolPdf.soft, fontSize: 12),
          ),
          pw.SizedBox(height: 18),
          pw.Text(amount, style: pw.TextStyle(font: head, fontSize: 40)),
          pw.SizedBox(height: 14),
          for (final f in facts) row(f),
          pw.SizedBox(height: 24),
          for (final l in lines) row(l),
          for (final (i, t) in totals.indexed)
            row(t, strong: i == totals.length - 1),
          pw.Spacer(),
          pw.Text(
            footnote,
            style: const pw.TextStyle(color: SchoolPdf.soft, fontSize: 9),
          ),
        ],
      ),
    ),
  );
  return document.save();
}
