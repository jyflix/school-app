import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/feature.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<void> open(
    WidgetTester tester,
    School school,
    Feature feature, {
    String? arg,
    required String as,
    Size size = const Size(390, 1700),
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    school.session.signInAs(as);
    useScreen(tester, size);
    await pumpPage(
      tester,
      school,
      appPages.build(feature, arg),
      textScale: textScale,
      brightness: brightness,
    );
    await settle(tester);
  }

  /// Maya has the first thing on today's menu, orders have closed, and only now
  /// does the school learn that she must not have it.
  School unsafeLunch() {
    final (s, pass) = tickingSchool();
    final dish = s.canteen.menuOn(s.clock.today).first;
    s.canteen.order(Cast.maya, s.clock.today, [dish.id]);
    pass(const Duration(hours: 1, minutes: 20));
    s.directory.updatePerson(
      s.directory.student(Cast.maya).copyWith(allergies: [dish.contains.first]),
    );
    s.canteen.recheck(Cast.maya);
    return s;
  }

  for (final (screen, scale, brightness) in const [
    (Size(390, 1500), 1.0, Brightness.light),
    (Size(390, 1500), 1.0, Brightness.dark),
    (Size(320, 1500), 1.6, Brightness.light),
  ]) {
    testWidgets(
      'an unsafe lunch is never confirmed, $screen ${brightness.name}',
      (tester) async {
        final s = unsafeLunch();
        final name = '${screen.width.round()}-${brightness.name}';
        await open(
          tester,
          s,
          Feature.canteen,
          arg: Cast.maya,
          as: Cast.anita,
          size: screen,
          textScale: scale,
          brightness: brightness,
        );
        expect(find.textContaining('Maya is allergic to. Orders'), findsOne);
        expect(find.textContaining('Ordered for'), findsNothing);
        expect(find.byType(DrawnTick), findsNothing);
        await shot(tester, 'unsafe-parent-$name');

        await open(
          tester,
          s,
          Feature.canteen,
          as: Cast.mbeki,
          size: screen,
          textScale: scale,
          brightness: brightness,
        );
        expect(
          tester.getTopLeft(find.text('Do not serve')).dy,
          lessThan(tester.getTopLeft(find.text('To cook')).dy),
        );
        expect(find.textContaining('Maya Fernandes'), findsOne);
        await shot(tester, 'unsafe-kitchen-$name');
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
