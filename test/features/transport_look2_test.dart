import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/transport/check/bus_side.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);
  for (final b in Brightness.values) {
    testWidgets('side ${b.name}', (tester) async {
      final school = demoSchool();
      useScreen(tester, const Size(1100, 230));
      const all = TransportStore.checklist;
      Widget bus(Map<String, bool?> m) =>
          SizedBox(width: 350, height: 200, child: BusSide(marks: m));
      await pumpPage(
        tester,
        school,
        Scaffold(
          body: Row(
            spacing: 12,
            children: [
              bus(const {}),
              bus({all[0]: true, all[3]: true, all[5]: true, all[6]: false}),
              bus({for (final a in all) a: true}),
            ],
          ),
        ),
        role: Role.driver,
        brightness: b,
      );
      await settle(tester, 300);
      await shot(tester, 'side-${b.name}', scale: 1.4);
    });
  }
}
