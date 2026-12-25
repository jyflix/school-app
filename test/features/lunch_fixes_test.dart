import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';

final _tuesday = DateTime(2026, 3, 17);
final _wednesday = DateTime(2026, 3, 18);

void main() {
  setUpAll(loadAppFonts);
  late School s;
  setUp(() => s = demoSchool());

  /// Lunch, opened from a page that going back leads to.
  Future<void> open(
    WidgetTester tester, {
    Role role = Role.parent,
    String? child,
    Size size = const Size(390, 1500),
  }) async {
    useScreen(tester, size);
    await pumpPage(
      tester,
      s,
      Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: AppButton(
              'Open',
              onPressed: () => context.open(Feature.canteen, arg: child),
            ),
          ),
        ),
      ),
      role: role,
    );
    await tester.tap(find.text('Open'));
    await settle(tester, 1200);
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await settle(tester, 900);
  }

  /// Puts something the child may eat on the tray of a day. Returns its price.
  Future<int> fill(
    WidgetTester tester,
    String student,
    DateTime day, {
    int from = 0,
  }) async {
    await tester.tap(find.text('${day.day}'));
    await settle(tester, 700);
    final dish = s.canteen
        .menuOn(day)
        .where((d) => s.canteen.conflicts(d, student).isEmpty)
        .elementAt(from);
    await tester.tap(find.text(dish.name));
    await settle(tester, 900);
    return dish.price;
  }

  Finder strip(String label) => find.bySemanticsLabel(label);
  String money(int cents) =>
      Fmt(now: _tuesday, use24Hour: false, currency: r'$').money(cents);

  testWidgets('lunch chosen for several days is ordered together', (
    tester,
  ) async {
    await open(tester, child: Cast.maya);
    final before = s.canteen.balance(Cast.maya);
    final cost =
        await fill(tester, Cast.maya, _tuesday) +
        await fill(tester, Cast.maya, _wednesday);
    await tester.tap(find.text('Order 2 lunches for ${money(cost)}'));
    await settle(tester, 900);
    expect(s.canteen.orderFor(Cast.maya, _tuesday), isNotNull);
    expect(s.canteen.orderFor(Cast.maya, _wednesday), isNotNull);
    expect(s.canteen.balance(Cast.maya), before - cost);

    // Nothing is left to ask about.
    await back(tester);
    expect(find.text('Open'), findsOne);
  });

  testWidgets('days and children can be picked back and forth quickly', (
    tester,
  ) async {
    await open(tester);
    for (final pick in ['18', '17', '18', 'Leo', 'Maya', 'Leo', 'Maya']) {
      await tester.tap(find.text(pick).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(tester.takeException(), isNull);
    }
    await settle(tester, 600);
    // The menu is still there to choose from.
    await fill(tester, Cast.maya, _wednesday);
    expect(find.textContaining('Order lunch for'), findsOne);
  });

  testWidgets('a day with a lunch that is not ordered yet is marked', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await open(tester, child: Cast.maya);
    await fill(tester, Cast.maya, _tuesday);
    await tester.tap(find.text('19'));
    await settle(tester, 700);
    expect(strip('Tuesday 17 March, today, not finished'), findsOne);
    expect(strip('Wednesday 18 March'), findsOne);

    // It can be ordered from here as well.
    await tester.tap(find.textContaining('Order lunch for today'));
    await settle(tester, 700);
    expect(strip('Tuesday 17 March, today, done'), findsOne);
    expect(s.canteen.orderFor(Cast.maya, _tuesday), isNotNull);
    handle.dispose();
  });

  testWidgets('leaving asks about lunches that are not ordered', (
    tester,
  ) async {
    await open(tester, child: Cast.leo);
    await fill(tester, Cast.leo, _tuesday);
    await tester.tap(find.text('Maya'));
    await settle(tester, 900);
    await fill(tester, Cast.maya, _wednesday);
    await back(tester);
    expect(
      find.text(
        "Leo's lunch for today is not ordered yet. "
        "Maya's lunch for tomorrow is not ordered yet.",
      ),
      findsOne,
    );
    await tester.tap(find.text('Keep choosing'));
    await settle(tester, 700);

    await tester.tap(find.textContaining('Order lunch for'));
    await settle(tester, 900);
    expect(s.canteen.orderFor(Cast.maya, _wednesday), isNotNull);
    await back(tester);
    expect(find.text("Leo's lunch for today is not ordered yet."), findsOne);
    await tester.tap(find.text('Leave'));
    await settle(tester, 900);
    expect(find.text('Open'), findsOne);
    expect(s.canteen.orderFor(Cast.leo, _tuesday), isNull);
  });

  testWidgets('one lunch can be ordered when the money is short for all', (
    tester,
  ) async {
    await open(tester, child: Cast.leo);
    final before = s.canteen.balance(Cast.leo);
    final first = await fill(tester, Cast.leo, _tuesday);
    final second = await fill(tester, Cast.leo, _wednesday);
    expect(first + second, greaterThan(before));
    expect(
      find.text(
        'The wallet is ${money(first + second - before)} short for 2 lunches.',
      ),
      findsOne,
    );
    expect(find.text('Top up the wallet'), findsOne);
    await tester.tap(find.text('Order only tomorrow'));
    await settle(tester, 900);
    expect(s.canteen.orderFor(Cast.leo, _wednesday), isNotNull);
    expect(s.canteen.orderFor(Cast.leo, _tuesday), isNull);
    expect(s.canteen.balance(Cast.leo), before - second);
  });

  testWidgets('says that the child has the day off', (tester) async {
    s.leave.apply(
      personId: Cast.leo,
      requestedBy: Cast.anita,
      kind: LeaveKind.family,
      from: _wednesday,
      to: _wednesday,
      reason: 'Cousin wedding',
    );
    s.leave.decide(s.leave.madeBy(Cast.anita).first.id, approve: true);
    await open(tester, child: Cast.leo);
    expect(find.text('Leo has this day off.'), findsNothing);
    await tester.tap(find.text('18'));
    await settle(tester, 700);
    expect(find.text('Leo has this day off.'), findsOne);
  });
}
