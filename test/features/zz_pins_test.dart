import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/features/progress/pin.dart';

import '../support/harness.dart';

const ids = [
  'sunrise',
  'steady',
  'fullmarks',
  'quiz',
  'perfect',
  'focus',
  'reader',
  'kind',
  'club',
  'curious',
  'highnoon',
  'hundred',
];

void main() {
  setUpAll(loadAppFonts);

  testWidgets('pin sheet', (tester) async {
    for (final b in Brightness.values) {
      useScreen(tester, const Size(700, 620));
      await pumpPage(
        tester,
        demoSchool(),
        Builder(
          builder: (context) => Scaffold(
            backgroundColor: context.colors.hill,
            body: Center(
              child: Wrap(
                spacing: 24,
                runSpacing: 24,
                children: [for (final id in ids) Pin(id, size: 145)],
              ),
            ),
          ),
        ),
        brightness: b,
      );
      await settle(tester, 600);
      await shot(tester, 'pins-${b.name}');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('badges', (tester) async {
    useScreen(tester, const Size(390, 900));
    await pumpPage(tester, demoSchool(), appPages.build(Feature.achievements));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 330));
      await shot(tester, 'sweep-$i');
    }
    await settle(tester, 1500);
    final g = await tester.startGesture(
      tester.getCenter(find.byType(Pin).at(1)),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await g.moveBy(const Offset(40, 18));
    await settle(tester, 700);
    await shot(tester, 'hold-right');
    await g.moveBy(const Offset(-80, -40));
    await settle(tester, 700);
    await shot(tester, 'hold-left');
    await g.up();
    await settle(tester, 900);
    await tester.tap(find.byType(Pin).at(1));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 130));
      await shot(tester, 'open-$i');
    }
    await settle(tester, 1800);
    await shot(tester, 'open-9');
    expect(tester.takeException(), isNull);
  });
}
