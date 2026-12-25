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

/// Shows [build] with a value the test can change.
Future<void Function(T)> pumpWith<T>(
  WidgetTester tester,
  T first,
  Widget Function(BuildContext context, T value) build, {
  bool calm = false,
}) async {
  useScreen(tester, Screens.phone);
  final value = ValueNotifier(first);
  addTearDown(value.dispose);
  await pumpPage(
    tester,
    demoSchool(),
    Scaffold(
      body: ValueListenableBuilder(
        valueListenable: value,
        builder: (context, v, _) => build(context, v),
      ),
    ),
    calm: calm,
  );
  await settle(tester, 600);
  return (v) => value.value = v;
}
