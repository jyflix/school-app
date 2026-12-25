import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/feature.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';

import 'harness.dart';

/// Finds an [AppButton] by its label. The same words may stand elsewhere too.
Finder button(String label) => find.byWidgetPredicate(
  (w) => w is AppButton && w.label == label,
  description: 'button "$label"',
);

/// Shows a page to someone, in place of whatever was there.
Future<void> openPage(
  WidgetTester tester,
  School s,
  Feature feature, {
  required String as,
  String? arg,
  Size size = const Size(390, 1700),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool calm = false,
}) async {
  s.session.signInAs(as);
  useScreen(tester, size);
  await tester.pumpWidget(const SizedBox());
  await pumpPage(
    tester,
    s,
    appPages.build(feature, arg),
    textScale: textScale,
    brightness: brightness,
    calm: calm,
  );
  await settle(tester);
}

/// Scrolls to something, taps it and waits for what follows.
Future<void> press(WidgetTester tester, Finder what, [int ms = 1200]) async {
  await tester.ensureVisible(what);
  await settle(tester, 300);
  await tester.tap(what);
  await settle(tester, ms);
}
