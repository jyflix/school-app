import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../core/core.dart';
import '../data/data.dart';

/// Shared pieces for the documents the app makes: report cards, receipts and
/// payslips.
abstract final class SchoolPdf {
  static const ink = PdfColor.fromInt(0xFF14171F);
  static const soft = PdfColor.fromInt(0xFF565E70);
  static const line = PdfColor.fromInt(0xFFDDE1EA);
  static const sun = PdfColor.fromInt(0xFFFFC93C);

  /// A4 with the app's own fonts. Load it once per document.
  static Future<pw.PageTheme> theme() async {
    Future<pw.Font> font(String name) async =>
        pw.Font.ttf(await rootBundle.load('assets/fonts/$name.ttf'));
    return pw.PageTheme(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(48),
      theme:
          pw.ThemeData.withFont(
            base: await font('AtkinsonHyperlegibleNext-Regular'),
            bold: await font('AtkinsonHyperlegibleNext-Bold'),
          ).copyWith(
            defaultTextStyle: const pw.TextStyle(color: ink, fontSize: 11),
          ),
    );
  }

  /// The heading font, for titles and big numbers.
  static Future<pw.Font> headFont() async =>
      pw.Font.ttf(await rootBundle.load('assets/fonts/Gabarito-Bold.ttf'));

  /// The school's name and address over a thin rule, with a small sun.
  static pw.Widget letterhead(SchoolInfo school, pw.Font head) => pw.Container(
    padding: const pw.EdgeInsets.only(bottom: 14),
    margin: const pw.EdgeInsets.only(bottom: 22),
    decoration: const pw.BoxDecoration(
      border: pw.Border(bottom: pw.BorderSide(color: line)),
    ),
    child: pw.Row(
      children: [
        pw.Container(
          width: 26,
          height: 26,
          decoration: const pw.BoxDecoration(
            color: sun,
            shape: pw.BoxShape.circle,
          ),
        ),
        pw.SizedBox(width: 12),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(school.name, style: pw.TextStyle(font: head, fontSize: 18)),
            pw.Text(
              '${school.address}  ${school.phone}',
              style: const pw.TextStyle(color: soft, fontSize: 9),
            ),
          ],
        ),
      ],
    ),
  );

  /// Opens the phone's share sheet with the finished document.
  static Future<bool> share(
    BuildContext context,
    String fileName,
    Future<Uint8List> Function(SchoolInfo school) build,
  ) async {
    final school = context.read<DirectoryStore>().info;
    try {
      final bytes = await build(school);
      return await Printing.sharePdf(bytes: bytes, filename: fileName);
    } on Exception catch (e) {
      debugPrint('Could not share $fileName: $e');
      if (context.mounted) {
        Toast.problem(context, 'This device could not open the share sheet.');
      }
      return false;
    }
  }
}
