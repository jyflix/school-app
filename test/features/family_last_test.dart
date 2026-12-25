import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';
import '../support/page_steps.dart';

final _tuesday = DateTime(2026, 3, 17);
final _wednesday = DateTime(2026, 3, 18);

void main() {
  setUpAll(loadAppFonts);

  /// Something on the menu of a day that a child may eat.
  Dish safe(School s, String student, DateTime day, [int n = 0]) => s.canteen
      .menuOn(day)
      .where((d) => s.canteen.conflicts(d, student).isEmpty)
      .elementAt(n);

  /// Follows a link as the mother of Maya and Leo, who has [picked] one of them.
  Future<void> follow(
    WidgetTester tester,
    School s,
    String link, {
    required String picked,
  }) async {
    s.session
      ..signInAs(Cast.anita)
      ..pickChild(picked);
    useScreen(tester, const Size(390, 1700));
    await tester.pumpWidget(const SizedBox());
    late BuildContext page;
    await pumpPage(
      tester,
      s,
      Builder(
        builder: (context) {
          page = context;
          return const Scaffold();
        },
      ),
    );
    page.openLink(link);
    await settle(tester, 1300);
  }

  testWidgets('a slip for both children opens for the one who is picked', (
    tester,
  ) async {
    final s = demoSchool();
    final slip = s.family.createForm(
      title: 'Photos on the school website',
      details: 'We would like to use class photos.',
      classIds: const ['5A', '8B'],
      dueOn: DateTime(2026, 3, 27),
      createdBy: Cast.cho,
    );
    void sign(String student) => s.family.sign(
      slip.id,
      studentId: student,
      signedBy: Cast.anita,
      agreed: true,
      signature: const [],
    );

    await follow(tester, s, 'consents:${slip.id}', picked: Cast.leo);
    expect(find.text('Sign for Leo'), findsOne);
    // Once Leo's is signed, it is the other one that still needs an answer.
    sign(Cast.leo);
    await follow(tester, s, 'consents:${slip.id}', picked: Cast.leo);
    expect(find.text('Sign for Maya'), findsOne);
    // With both signed it is about the child who is picked again.
    sign(Cast.maya);
    await follow(tester, s, 'consents:${slip.id}', picked: Cast.leo);
    expect(find.text('For Leo Fernandes, class 5A'), findsOne);
  });

  group('time off that is called off', () {
    final thursday = DateTime(2026, 3, 19);

    /// Wednesday off for Leo, which cancelled his lunch. The money for it has
    /// gone to another one since.
    (School, String) timeOff() {
      final s = demoSchool();
      expect(
        s.canteen.order(Cast.leo, _wednesday, [
          safe(s, Cast.leo, _wednesday).id,
        ]),
        isNull,
      );
      s.leave.apply(
        personId: Cast.leo,
        requestedBy: Cast.anita,
        kind: LeaveKind.family,
        from: _wednesday,
        to: _wednesday,
        reason: 'A wedding',
      );
      final id = s.leave.madeBy(Cast.anita).first.id;
      s.leave.decide(id, approve: true);
      expect(
        s.canteen.order(Cast.leo, thursday, [safe(s, Cast.leo, thursday).id]),
        isNull,
      );
      return (s, id);
    }

    testWidgets('does not promise a lunch that cannot be ordered', (
      tester,
    ) async {
      final (s, id) = timeOff();
      await openPage(tester, s, Feature.leave, as: Cast.anita, arg: id);
      await press(tester, button('Cancel this time off'));
      expect(find.textContaining('ordered again'), findsNothing);
      expect(
        find.textContaining(
          'Lunch on Wednesday 18 March is still cancelled. '
          'Not enough in the wallet.',
        ),
        findsOne,
      );
      await press(tester, button('Cancel this time off').last);
      expect(s.leave.request(id), isNull);
      expect(s.canteen.orderFor(Cast.leo, _wednesday), isNull);
    });

    testWidgets('promises it once there is money for it', (tester) async {
      final (s, id) = timeOff();
      s.canteen.topUp(Cast.leo, 2000, by: Cast.anita);
      await openPage(tester, s, Feature.leave, as: Cast.anita, arg: id);
      await press(tester, button('Cancel this time off'));
      expect(
        find.textContaining('Lunch on Wednesday 18 March is ordered again.'),
        findsOne,
      );
      await press(tester, button('Cancel this time off').last);
      expect(s.canteen.orderFor(Cast.leo, _wednesday), isNotNull);
    });
  });

  group('a lunch that is not ordered when orders close', () {
    late School s;
    late void Function(Duration) forward;

    /// Lunch for Maya, two minutes before orders close.
    Future<void> open(WidgetTester tester, [DateTime? day]) async {
      day ??= _tuesday;
      (s, forward) = tickingSchool(
        DateTime(day.year, day.month, day.day, 11, 38),
      );
      await openPage(
        tester,
        s,
        Feature.canteen,
        as: Cast.anita,
        arg: Cast.maya,
      );
    }

    Future<void> pass(WidgetTester tester, Duration time) async {
      forward(time);
      s.clock.wake();
      await settle(tester, 1000);
    }

    Future<void> tap(WidgetTester tester, String text) =>
        press(tester, find.text(text), 900);

    testWidgets('is spoken of on the day it was for', (tester) async {
      await open(tester);
      await tap(tester, safe(s, Cast.maya, _tuesday).name);
      expect(find.textContaining('Order lunch for'), findsOne);
      await pass(tester, const Duration(minutes: 2));
      // Today is still what they are looking at.
      expect(find.text('Order lunch'), findsNothing);
      expect(
        find.text(
          'Orders for today closed at 11:40 am, so Maya has no lunch today.',
        ),
        findsOne,
      );
      // Another day can be chosen.
      await tap(tester, '18');
      await tap(tester, safe(s, Cast.maya, _wednesday).name);
      expect(find.textContaining('Order lunch for'), findsOne);
      expect(find.textContaining('Maya has no lunch today.'), findsOne);
      // By the next morning it is old news, and there is a new menu.
      await pass(tester, const Duration(hours: 21));
      expect(find.textContaining('no lunch today'), findsNothing);
    });

    testWidgets('is not left out when others are ordered with it', (
      tester,
    ) async {
      await open(tester);
      await tap(tester, safe(s, Cast.maya, _tuesday).name);
      await tap(tester, '18');
      await tap(tester, safe(s, Cast.maya, _wednesday).name);
      expect(find.textContaining('Order 2 lunches for'), findsOne);
      await pass(tester, const Duration(minutes: 2));
      expect(find.textContaining('Maya has no lunch today.'), findsOne);
      await press(tester, find.textContaining('Order lunch for'));
      expect(s.canteen.orderFor(Cast.maya, _wednesday), isNotNull);
      expect(find.textContaining('Maya has no lunch today.'), findsOne);
    });

    testWidgets('may be for the other child, or a change', (tester) async {
      await open(tester);
      final first = safe(s, Cast.maya, _tuesday);
      expect(s.canteen.order(Cast.maya, _tuesday, [first.id]), isNull);
      await settle(tester, 600);
      await tap(tester, safe(s, Cast.maya, _tuesday, 1).name);
      await tap(tester, 'Leo');
      await tap(tester, safe(s, Cast.leo, _tuesday).name);
      await pass(tester, const Duration(minutes: 2));
      expect(
        find.text(
          'Orders for today closed at 11:40 am, so Leo has no lunch today '
          "and Maya's lunch stays as it was ordered.",
        ),
        findsOne,
      );
      expect(s.canteen.orderFor(Cast.maya, _tuesday)!.dishIds, [first.id]);
    });

    testWidgets('on a Friday turns to the next week', (tester) async {
      final friday = DateTime(2026, 3, 20);
      await open(tester, friday);
      await tap(tester, safe(s, Cast.maya, friday).name);
      await pass(tester, const Duration(minutes: 2));
      expect(find.textContaining('Maya has no lunch today.'), findsOne);
      await tap(tester, safe(s, Cast.maya, DateTime(2026, 3, 23)).name);
      expect(find.textContaining('Order lunch for'), findsOne);
    });

    testWidgets('and one that was only looked at is not', (tester) async {
      await open(tester);
      final dish = safe(s, Cast.maya, _tuesday).name;
      await tap(tester, dish);
      // Off the tray again.
      await tap(tester, dish);
      await pass(tester, const Duration(minutes: 2));
      expect(find.textContaining('no lunch today'), findsNothing);
    });
  });
}
