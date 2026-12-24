import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/progress/report_card.dart';
import 'package:school_app/features/progress/report_pdf.dart';
import 'package:school_app/features/progress/report_sheet.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);
  final dir = Platform.environment['SHOTS']!;

  testWidgets('fold frames', (tester) async {
    for (final b in Brightness.values) {
      useScreen(tester, const Size(390, 1150));
      final school = demoSchool();
      await pumpPage(tester, school, const ReportCardPage(), brightness: b);
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 190));
        await shot(tester, 'fold-${b.name}-$i');
      }
      expect(tester.takeException(), isNull);
      if (b == Brightness.light) {
        final context = tester.element(find.byType(ReportCardPage));
        final data = ReportCardData.of(
          context,
          school.directory.student(Cast.maya),
          school.exams.exam('ex-mid'),
        );
        final fmt = context.fmt;
        final bytes = await tester.runAsync(() => buildReportPdf(data, fmt));
        File('$dir/report.pdf').writeAsBytesSync(bytes!);
      }
      await tester.pumpWidget(const SizedBox());
    }
  });
}
