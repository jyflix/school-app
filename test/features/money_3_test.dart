import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/money/bits.dart';
import 'package:school_app/features/money/pay_details.dart';
import 'package:school_app/features/money/tray.dart';

import '../support/harness.dart';

final _today = DateTime(2026, 3, 17);
final _tomorrow = DateTime(2026, 3, 18);
final _march = DateTime(2026, 3);

/// Drags the slider on screen all the way across.
Future<void> slide(WidgetTester tester) async {
  final at = tester.getRect(find.byType(SlideAction));
  final finger = await tester.startGesture(at.topLeft + const Offset(30, 30));
  await finger.moveBy(const Offset(30, 0));
  await tester.pump(const Duration(milliseconds: 16));
  await finger.moveBy(Offset(at.width, 0));
  await tester.pump(const Duration(milliseconds: 16));
  await finger.up();
  await tester.pump();
}

/// A large amount. Its digits are separate widgets, so its text cannot be found.
Finder bigMoney(int cents) => find.byWidgetPredicate(
  (w) => w is BigMoney && w.cents == cents,
  description: 'a large amount of $cents cents',
);

/// Any number whose digits roll.
Finder rolling(String text) => find.byWidgetPredicate(
  (w) => w is Odometer && w.text == text,
  description: 'rolling number "$text"',
);

void main() {
  setUpAll(loadAppFonts);
  late School s;
  setUp(() => s = demoSchool());

  Future<void> open(
    WidgetTester tester,
    Feature feature, {
    required Role role,
    String? arg,
    bool calm = false,
    Size size = Screens.phone,
  }) async {
    useScreen(tester, size);
    await pumpPage(
      tester,
      s,
      appPages.build(feature, arg),
      role: role,
      calm: calm,
    );
    await settle(tester);
  }

  /// The dishes standing on the tray.
  List<String> onTray(WidgetTester tester) => [
    for (final d in tester.widget<Tray>(find.byType(Tray)).dishes) d.name,
  ];

  group('Payday', () {
    testWidgets('pays everyone once, and never twice', (tester) async {
      final waiting = s.finance.unpaidStaff(_march);
      final net = waiting.fold(
        0,
        (sum, x) => sum + s.finance.preview(x, _march).net,
      );
      expect(waiting, hasLength(20));
      await open(tester, Feature.payroll, role: Role.accountant);
      expect(bigMoney(net), findsOneWidget);
      await slide(tester);
      expect(s.finance.unpaidStaff(_march), isEmpty);
      expect(s.finance.payslipsIn(_march), hasLength(20));

      // The envelope sets off with the next frame. It has not reached the end
      // of the list yet.
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.textContaining('of 20 people paid'), findsWidgets);
      expect(find.byType(SlideAction), findsNothing);
      // All of it takes less than two and a half seconds.
      for (var i = 0; i < 17; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('20 people paid'), findsOne);
      expect(find.text('PAID'), findsOne);
      expect(find.text('MARCH'), findsOne);
      await settle(tester, 600);
      expect(find.text('Paid out to 20 people'), findsNothing);

      // Opened again, there is nobody left to pay.
      await tester.pumpWidget(const SizedBox());
      await open(tester, Feature.payroll, role: Role.accountant);
      expect(find.text('Paid out to 20 people'), findsOne);
      expect(find.byType(SlideAction), findsNothing);
      expect(s.finance.runPayroll(_march), isEmpty);
      expect(s.finance.payslipsIn(_march), hasLength(20));
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows the end at once with motion turned off', (tester) async {
      await open(tester, Feature.payroll, role: Role.admin, calm: true);
      await slide(tester);
      await tester.pump();
      expect(find.text('20 people paid'), findsOne);
      expect(find.text('PAID'), findsOne);
      expect(tester.takeException(), isNull);
    });

    testWidgets('can be walked away from halfway', (tester) async {
      await open(tester, Feature.payroll, role: Role.accountant);
      await slide(tester);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
      expect(s.finance.payslipsIn(_march), hasLength(20));
      expect(tester.takeException(), isNull);
    });

    testWidgets('looks back on earlier months without changing them', (
      tester,
    ) async {
      await open(tester, Feature.payroll, role: Role.accountant);
      await tester.tap(roundButton('Earlier month'));
      await settle(tester, 900);
      expect(find.text('February'), findsOne);
      expect(find.text('Paid Fri 27 Feb'), findsOne);
      expect(find.byType(SlideAction), findsNothing);
    });

    testWidgets("opens a person's pay", (tester) async {
      await open(tester, Feature.payroll, role: Role.accountant);
      await tester.tap(find.text('Mr Okafor'));
      await settle(tester, 900);
      expect(find.text('Net pay for March'), findsOne);
      expect(find.text('Not paid yet'), findsOne);
      expect(find.byType(PayBreakdown), findsOne);
      expect(find.text(r'$4,350'), findsOne);
      expect(find.text(r'$783'), findsOne);
      expect(find.text('Share as PDF'), findsNothing);
    });
  });

  group('Payslips', () {
    testWidgets('are only my own, and open to show how they add up', (
      tester,
    ) async {
      await open(tester, Feature.payslips, role: Role.teacher);
      expect(
        find.text('March is not paid yet. The last 4 were paid on the 27th.'),
        findsOne,
      );
      final mine = s.finance.payslipsFor(Cast.okafor);
      expect(bigMoney(mine.first.net), findsOneWidget);
      await tester.tap(find.text('See how it adds up'));
      await settle(tester, 900);
      expect(find.text('Show less'), findsOne);
      expect(find.text('Gross pay'), findsOne);
      expect(find.text(r'$4,350'), findsOne);
    });

    testWidgets('gain a new month as soon as it is paid', (tester) async {
      await open(tester, Feature.payslips, role: Role.driver);
      expect(find.text('February'), findsOne);
      s.finance.runPayroll(_march);
      await settle(tester, 1200);
      expect(find.text('March'), findsOne);
      expect(find.text('Paid Tuesday 17 March'), findsOne);
      expect(find.textContaining('is not paid yet'), findsNothing);
      // February has moved down to the earlier ones.
      expect(find.text('Paid 27 Feb'), findsOne);
    });
  });

  group('Lunch', () {
    testWidgets('is ordered, changed and cancelled', (tester) async {
      await open(
        tester,
        Feature.canteen,
        role: Role.parent,
        size: const Size(390, 1500),
      );
      final before = s.canteen.balance(Cast.maya);
      await tester.tap(find.text('Wed'));
      await settle(tester, 700);

      await tester.tap(find.text('Yellow dal and flatbread'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(DishHop), findsOne);
      await settle(tester, 900);
      expect(find.byType(DishHop), findsNothing);
      await tester.tap(find.text('Water'));
      await settle(tester, 900);
      expect(onTray(tester), ['Yellow dal and flatbread', 'Water']);

      await tester.tap(find.text(r'Order lunch for $4.60'));
      await settle(tester, 900);
      expect(s.canteen.orderFor(Cast.maya, _tomorrow)!.total, 460);
      expect(bigMoney(before - 460), findsOneWidget);
      expect(find.text('Ordered for tomorrow'), findsOne);

      // The water goes back to the menu.
      await tester.tap(find.text('Water'));
      await settle(tester, 900);
      expect(onTray(tester), ['Yellow dal and flatbread']);
      await tester.tap(find.text(r'Change order to $4'));
      await settle(tester, 900);
      expect(s.canteen.orderFor(Cast.maya, _tomorrow)!.total, 400);
      expect(bigMoney(before - 400), findsOneWidget);

      await tester.tap(find.text('Cancel lunch'));
      await settle(tester, 600);
      await tester.tap(find.text('Keep it'));
      await settle(tester, 600);
      expect(s.canteen.orderFor(Cast.maya, _tomorrow), isNotNull);
      await tester.tap(find.text('Cancel lunch'));
      await settle(tester, 600);
      await tester.tap(find.text('Cancel lunch').last);
      await settle(tester, 900);
      expect(s.canteen.orderFor(Cast.maya, _tomorrow), isNull);
      expect(bigMoney(before), findsOneWidget);
      expect(onTray(tester), isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('never puts a dish someone is allergic to on the tray', (
      tester,
    ) async {
      await open(
        tester,
        Feature.canteen,
        role: Role.parent,
        arg: Cast.leo,
        size: const Size(390, 1500),
      );
      expect(find.text('Leo is allergic to peanuts'), findsOne);
      await tester.tap(find.text('Satay noodles'));
      await settle(tester, 900);
      expect(onTray(tester), isEmpty);
      expect(find.byType(DishHop), findsNothing);
      final satay = s.canteen
          .menuOn(_today)
          .firstWhere((d) => d.name == 'Satay noodles');
      expect(s.canteen.order(Cast.leo, _today, [satay.id]), isNotNull);
      expect(s.canteen.orderFor(Cast.leo, _today), isNull);

      // Maya can have it.
      await tester.tap(find.text('Maya'));
      await settle(tester, 900);
      expect(find.textContaining('is allergic'), findsNothing);
      await tester.tap(find.text('Satay noodles'));
      await settle(tester, 900);
      expect(onTray(tester), ['Satay noodles']);
    });

    testWidgets('that costs too much asks for a top-up first', (tester) async {
      await open(
        tester,
        Feature.canteen,
        role: Role.parent,
        arg: Cast.leo,
        size: const Size(390, 1500),
      );
      expect(bigMoney(540), findsOneWidget);
      await tester.tap(find.text('Baked fish and potatoes'));
      await settle(tester, 700);
      await tester.tap(find.text('Vegetable soup'));
      await settle(tester, 700);
      expect(
        find.text(
          r'The wallet is $1.80 short. Top it up or take something off.',
        ),
        findsOne,
      );
      expect(find.textContaining('Order lunch'), findsNothing);

      await tester.tap(find.text('Top up the wallet'));
      await settle(tester, 700);
      expect(find.text('Practice payment. No card is charged.'), findsOne);
      await tester.tap(find.text(r'$10'));
      await settle(tester, 400);
      expect(find.text(r'Slide to add $10'), findsOne);
      await slide(tester);
      await settle(tester, 1200);
      expect(s.canteen.balance(Cast.leo), 1540);
      expect(bigMoney(1540), findsOneWidget);
      expect(
        s.inbox.forPerson(Cast.leo).first.title,
        'Your lunch wallet was topped up',
      );

      await tester.tap(find.text(r'Order lunch for $7.20'));
      await settle(tester, 900);
      expect(s.canteen.balance(Cast.leo), 820);
      await tester.tap(roundButton('Wallet history'));
      await settle(tester, 700);
      expect(find.text('Lunch order'), findsWidgets);
      expect(find.text('Top-up from Anita Fernandes'), findsWidgets);
    });

    testWidgets('for today can be changed until lunch starts', (tester) async {
      final (school, advance) = tickingSchool();
      s = school;
      await open(
        tester,
        Feature.canteen,
        role: Role.student,
        size: const Size(390, 1500),
      );
      expect(
        find.text('Order by 11:40 am. You can change it until then.'),
        findsOne,
      );
      expect(find.text('Top up'), findsNothing);
      await tester.tap(find.text('Vegetable soup'));
      await settle(tester, 700);
      await tester.tap(find.text(r'Order lunch for $2.20'));
      await settle(tester, 700);
      expect(find.text('Ordered for today'), findsOne);
      expect(find.text('Change or cancel it by 11:40 am.'), findsOne);
      await tester.tap(find.text('Water'));
      await settle(tester, 900);
      await tester.tap(find.textContaining('Change order to'));
      await settle(tester, 700);
      expect(s.canteen.orderFor(Cast.maya, _today)!.dishIds, hasLength(2));

      // After lunch the page moves on to tomorrow by itself.
      advance(const Duration(hours: 2));
      school.clock.notifyListeners();
      await settle(tester, 900);
      expect(find.text('Yellow dal and flatbread'), findsOne);
      await tester.tap(find.text('Tue'));
      await settle(tester, 700);
      expect(
        find.text('Ordered for today. It can no longer be changed.'),
        findsOne,
      );
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('can be chosen with motion turned off', (tester) async {
      await open(
        tester,
        Feature.canteen,
        role: Role.student,
        calm: true,
        size: const Size(390, 1500),
      );
      await tester.tap(find.text('Vegetable soup'));
      await tester.pump();
      expect(find.byType(DishHop), findsNothing);
      expect(onTray(tester), ['Vegetable soup']);
      await tester.tap(find.text(r'Order lunch for $2.20'));
      await tester.pump();
      expect(s.canteen.orderFor(Cast.maya, _today)!.total, 220);
      expect(tester.takeException(), isNull);
    });
  });

  group('A link to lunch', () {
    testWidgets('opens the child it is about', (tester) async {
      await open(tester, Feature.canteen, role: Role.parent, arg: Cast.leo);
      expect(s.session.focusStudent.id, Cast.leo);
      expect(bigMoney(s.canteen.balance(Cast.leo)), findsOneWidget);
    });

    for (final (id, role) in const [
      ('stu-gone', Role.parent),
      ('stu-096', Role.parent),
      (Cast.leo, Role.student),
    ]) {
      testWidgets('about $id stays closed for a ${role.name}', (tester) async {
        await open(tester, Feature.canteen, role: role, arg: id);
        expect(find.text('No lunch to show here'), findsOne);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('shows the kitchen to the front desk', (tester) async {
      await open(tester, Feature.canteen, role: Role.frontDesk, arg: Cast.leo);
      expect(find.text('of 156 students have ordered'), findsOne);
    });
  });

  testWidgets('The kitchen counts what to cook today and tomorrow', (
    tester,
  ) async {
    await open(
      tester,
      Feature.canteen,
      role: Role.frontDesk,
      size: const Size(390, 1500),
    );
    final orders = s.canteen.ordersOn(_today);
    expect(rolling('${orders.length}'), findsWidgets);
    for (final MapEntry(key: dish, value: n)
        in s.canteen.kitchenCount(_today).entries) {
      expect(find.text(dish.name), findsOne);
      expect(rolling('$n'), findsWidgets);
    }
    await tester.tap(find.text('Tomorrow'));
    await settle(tester, 900);
    expect(rolling('0'), findsOne);
    expect(find.text('On the menu'), findsOne);

    s.canteen.order(Cast.maya, _tomorrow, [
      s.canteen.menuOn(_tomorrow).first.id,
    ]);
    await settle(tester, 900);
    expect(find.text('To cook'), findsOne);
    expect(rolling('1'), findsNWidgets(2));
  });

  test('Orders and payslips can be read for everyone at once', () {
    final today = s.canteen.ordersOn(_today);
    expect(today.length, greaterThan(50));
    expect(today.every((o) => sameDay(o.date, _today)), isTrue);
    expect({for (final o in today) o.studentId}, hasLength(today.length));
    expect(s.canteen.ordersOn(_tomorrow), isEmpty);
    s.canteen.order(Cast.maya, _tomorrow, [
      s.canteen.menuOn(_tomorrow).first.id,
    ]);
    expect(s.canteen.ordersOn(_tomorrow).single.studentId, Cast.maya);

    expect(s.finance.payslipsIn(DateTime(2026, 2)), hasLength(20));
    expect(s.finance.payslipsIn(_march), isEmpty);
    s.finance.runPayroll(_march);
    expect(
      s.finance
          .payslipsIn(DateTime(2026, 3, 20))
          .fold(0, (n, p) => n + p.gross),
      s.finance.payrollIn(_march),
    );
  });
}
