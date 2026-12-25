import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/school.dart';

void main() {
  List<AppAlert> about(School s, String id, String words) => [
    for (final a in s.inbox.forPerson(id))
      if (a.title.contains(words)) a,
  ];

  void allergies(School s, String id, List<String> now) {
    s.directory.updatePerson(s.directory.student(id).copyWith(allergies: now));
    s.canteen.recheck(id);
  }

  /// Something on the menu with an allergen in it, ordered for Maya.
  Dish orderFor(School s, DateTime day) {
    final dish = s.canteen
        .menuOn(day)
        .firstWhere(
          (d) =>
              d.contains.isNotEmpty &&
              s.canteen.conflicts(d, Cast.maya).isEmpty,
        );
    expect(s.canteen.order(Cast.maya, day, [dish.id]), isNull);
    return dish;
  }

  test(
    'a new allergy cancels the lunches it rules out, and pays them back',
    () {
      final s = demoSchool();
      final today = s.clock.today;
      final before = s.canteen.balance(Cast.maya);
      final dish = orderFor(s, today);
      orderFor(s, nextSchoolDay(today));
      allergies(s, Cast.maya, [dish.contains.first]);

      expect(s.canteen.orderFor(Cast.maya, today), isNull);
      expect(about(s, Cast.anita, "Maya's lunch was cancelled").length, 1);
      expect(about(s, Cast.maya, 'Your lunch was cancelled').length, 1);
      expect(about(s, Cast.mbeki, 'Maya'), isEmpty);
      final left = s.canteen.orderFor(Cast.maya, nextSchoolDay(today));
      expect(s.canteen.balance(Cast.maya), before - (left?.total ?? 0));
    },
  );

  test('a lunch the child may still eat is left alone', () {
    final s = demoSchool();
    orderFor(s, s.clock.today);
    final unread = s.inbox.unread(Cast.anita);
    allergies(s, Cast.maya, ['Bee stings']);
    expect(s.canteen.orderFor(Cast.maya, s.clock.today), isNotNull);
    expect(s.inbox.unread(Cast.anita), unread);
  });

  test('once orders have closed, the family and the front desk are told', () {
    final (s, pass) = tickingSchool();
    final dish = orderFor(s, s.clock.today);
    final paid = s.canteen.balance(Cast.maya);
    pass(const Duration(hours: 1, minutes: 20));
    allergies(s, Cast.maya, [dish.contains.first]);

    final order = s.canteen.orderFor(Cast.maya, s.clock.today)!;
    expect(s.canteen.clashes(order).single.dish, dish);
    expect(s.canteen.balance(Cast.maya), paid);
    for (final id in [Cast.anita, Cast.maya, Cast.mbeki]) {
      expect(s.inbox.forPerson(id).first.about, order.id);
    }
    // Saving the same allergies again says nothing new.
    s.inbox.markAllRead(Cast.anita);
    allergies(s, Cast.maya, [dish.contains.first, 'Bee stings']);
    expect(s.inbox.unread(Cast.anita), 0);
    // It was a mistake, so the warning goes.
    allergies(s, Cast.maya, []);
    expect(s.inbox.forPerson(Cast.anita).first.about, isNot(order.id));
    expect(s.inbox.forPerson(Cast.mbeki).first.about, isNot(order.id));
  });

  test('a student who left is not cooked for, but is again if they return', () {
    final (s, pass) = tickingSchool();
    final today = s.clock.today;
    final tomorrow = nextSchoolDay(today);
    final before = s.canteen.balance(Cast.maya);
    orderFor(s, today);
    final dish = orderFor(s, tomorrow);
    s.directory.setActive(Cast.maya, active: false);
    expect(s.canteen.orderFor(Cast.maya, today), isNull);
    expect(s.canteen.orderFor(Cast.maya, tomorrow), isNull);
    expect(s.canteen.balance(Cast.maya), before);

    // The next morning it was all a mistake. One lunch has gone by.
    pass(const Duration(hours: 22));
    s.directory.setActive(Cast.maya, active: true);
    expect(s.canteen.orderFor(Cast.maya, today), isNull);
    expect(s.canteen.orderFor(Cast.maya, tomorrow)?.dishIds, [dish.id]);
    expect(s.canteen.balance(Cast.maya), before - dish.price);
  });

  test('a new allergy says nothing about a lunch that is over', () {
    final (s, pass) = tickingSchool();
    final dish = orderFor(s, s.clock.today);
    final people = [Cast.anita, Cast.maya, Cast.mbeki];
    final before = [for (final id in people) s.inbox.forPerson(id).length];
    // 2:10 pm.
    pass(const Duration(hours: 3, minutes: 46));
    allergies(s, Cast.maya, [dish.contains.first]);
    expect([for (final id in people) s.inbox.forPerson(id).length], before);
  });

  group('approving a day off', () {
    LeaveRequest ask(School s, DateTime from, DateTime to) {
      s.leave.apply(
        personId: Cast.maya,
        requestedBy: Cast.anita,
        kind: LeaveKind.sick,
        from: from,
        to: to,
        reason: 'Fever',
      );
      return s.leave.madeBy(Cast.anita).first;
    }

    test('cancels the lunches on it, pays them back and says so', () {
      final s = demoSchool();
      final wednesday = DateTime(2026, 3, 18);
      final thursday = DateTime(2026, 3, 19);
      final before = s.canteen.balance(Cast.maya);
      for (final day in [s.clock.today, wednesday, thursday]) {
        orderFor(s, day);
      }
      final today = s.canteen.orderFor(Cast.maya, s.clock.today)!;
      final request = ask(s, wednesday, thursday);
      expect(s.canteen.orderFor(Cast.maya, wednesday), isNotNull);
      s.leave.decide(request.id, approve: true, reply: 'Get well soon.');

      expect(s.canteen.orderFor(Cast.maya, wednesday), isNull);
      expect(s.canteen.orderFor(Cast.maya, thursday), isNull);
      expect(s.canteen.orderFor(Cast.maya, s.clock.today), today);
      expect(s.canteen.balance(Cast.maya), before - today.total);
      final said = about(s, Cast.anita, 'Leave approved').first.body;
      expect(said, startsWith('Get well soon.'));
      expect(said, contains('2 lunches'));
    });

    test('leaves the lunch of a day they came in for', () {
      final s = demoSchool();
      final today = s.clock.today;
      orderFor(s, today);
      final request = ask(s, today, today);
      s.frontDesk.logLate(Cast.maya, 'Feels better');
      s.leave.decide(request.id, approve: true);
      expect(s.canteen.orderFor(Cast.maya, today), isNotNull);
    });

    test('leaves a lunch alone when orders have closed, or it is declined', () {
      final (s, pass) = tickingSchool();
      orderFor(s, s.clock.today);
      s.leave.decide(ask(s, s.clock.today, s.clock.today).id, approve: false);
      expect(s.canteen.orderFor(Cast.maya, s.clock.today), isNotNull);
      final request = ask(s, s.clock.today, s.clock.today);
      pass(const Duration(hours: 1, minutes: 30));
      s.leave.decide(request.id, approve: true);
      expect(s.canteen.orderFor(Cast.maya, s.clock.today), isNotNull);
      expect(
        about(s, Cast.anita, 'Leave approved').first.body,
        isNot(contains('lunch')),
      );
    });
  });

  test("today's lunch can be changed and cancelled until orders close", () {
    final (s, pass) = tickingSchool();
    final today = s.clock.today;
    final before = s.canteen.balance(Cast.maya);
    final menu = s.canteen.menuOn(today);
    expect(s.canteen.order(Cast.maya, today, [menu[0].id]), isNull);
    expect(s.canteen.order(Cast.maya, today, [menu[4].id]), isNull);
    s.canteen.cancelOrder(s.canteen.orderFor(Cast.maya, today)!.id);
    expect(s.canteen.balance(Cast.maya), before);

    expect(s.canteen.order(Cast.maya, today, [menu[0].id]), isNull);
    pass(const Duration(hours: 1, minutes: 16));
    expect(s.canteen.order(Cast.maya, today, [menu[4].id]), isNotNull);
    final order = s.canteen.orderFor(Cast.maya, today)!;
    s.canteen.cancelOrder(order.id);
    expect(s.canteen.orderFor(Cast.maya, today)?.dishIds, [menu[0].id]);
    expect(s.canteen.balance(Cast.maya), before - order.total);
  });

  test('a wallet that runs low is mentioned once', () {
    final s = demoSchool();
    final today = s.clock.today;
    final menu = s.canteen.menuOn(today);
    // Orders until little is left.
    var day = today;
    while (s.canteen.balance(Cast.maya) >= CanteenStore.lowBalance) {
      s.canteen.order(Cast.maya, day, [
        s.canteen
            .menuOn(day)
            .firstWhere((d) => s.canteen.conflicts(d, Cast.maya).isEmpty)
            .id,
      ]);
      day = nextSchoolDay(day);
    }
    final low = about(s, Cast.anita, 'wallet is low').single;
    // It may be a Friday, or an order for next week.
    expect(low.body, isNot(contains('tomorrow')));
    s.canteen.order(Cast.maya, today, [menu.last.id]);
    s.canteen.topUp(Cast.maya, 5000, by: Cast.anita);
    expect(about(s, Cast.anita, 'wallet is low'), isEmpty);
  });
}
