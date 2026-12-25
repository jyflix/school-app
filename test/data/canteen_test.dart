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

  test('a warning about a lunch is given once, also when it was cleared', () {
    final (s, pass) = tickingSchool();
    final dish = orderFor(s, s.clock.today);
    pass(const Duration(hours: 1, minutes: 20));
    allergies(s, Cast.maya, [dish.contains.first]);
    s.inbox
      ..markAllRead(Cast.mbeki)
      ..clearRead(Cast.mbeki)
      ..markAllRead(Cast.anita);
    allergies(s, Cast.maya, [dish.contains.first, 'Bee stings']);
    expect(s.inbox.unread(Cast.mbeki), 0);
    expect(s.inbox.unread(Cast.anita), 0);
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

    group('that turns out not to be off orders lunch again', () {
      final wednesday = DateTime(2026, 3, 18);
      final thursday = DateTime(2026, 3, 19);
      final friday = DateTime(2026, 3, 20);
      late School s;
      late void Function(Duration) pass;
      late LeaveRequest request;
      late int before;

      /// The days of this week with lunch ordered.
      List<int> lunches() => [
        for (var d = wednesday; !d.isAfter(friday); d = addDays(d, 1))
          if (s.canteen.orderFor(Cast.maya, d) != null) d.day,
      ];

      setUp(() {
        (s, pass) = tickingSchool();
        for (var d = wednesday; !d.isAfter(friday); d = addDays(d, 1)) {
          orderFor(s, d);
        }
        before = s.canteen.balance(Cast.maya);
        request = ask(s, wednesday, friday);
        s.leave.decide(request.id, approve: true);
        expect(lunches(), isEmpty);
      });

      test('when the teacher approved it by mistake', () {
        s.leave.reopen(request.id);
        expect(lunches(), [18, 19, 20]);
        expect(s.canteen.balance(Cast.maya), before);
        // Approving it once more cancels them once more.
        s.leave.decide(request.id, approve: true);
        expect(lunches(), isEmpty);
      });

      test('when the answer becomes a no', () {
        for (final a in s.inbox.forPerson(Cast.anita)) {
          s.inbox.markRead(a.id);
        }
        s.leave.decide(request.id, approve: false, reply: 'There is a test.');
        expect(lunches(), [18, 19, 20]);
        final said = about(s, Cast.anita, 'after all').single.body;
        expect(said, contains('The 3 lunches for those days are ordered'));
      });

      test('when the family calls it off', () {
        expect(
          s.leave.lunchIfBack(request, from: wednesday, why: true),
          'The 3 lunches for those days are ordered again.',
        );
        s.leave.cancel(request.id);
        expect(lunches(), [18, 19, 20]);
      });

      test('from the day they are back early', () {
        // Thursday morning. Nobody needs Wednesday's lunch any more.
        pass(const Duration(days: 1, hours: 22));
        s.leave.comeBack(request.id, s.clock.today, by: Cast.okafor);
        expect(lunches(), [19, 20]);
        final said = about(s, Cast.anita, 'is back on').single.body;
        expect(said, contains('The 2 lunches for those days are ordered'));
      });

      test('unless the wallet is empty by then', () {
        final rest = s.canteen.balance(Cast.maya);
        s.canteen.topUp(Cast.maya, -rest, by: Cast.anita);
        s.leave.decide(request.id, approve: false);
        expect(lunches(), isEmpty);
        expect(
          about(s, Cast.anita, 'Leave not approved').first.body,
          contains('are still cancelled'),
        );
      });

      test('as far as the money goes, and says so before and after', () {
        final two = [wednesday, thursday].fold(0, (sum, d) {
          final dish = orderFor(s, d);
          s.canteen.cancelOrder(s.canteen.orderFor(Cast.maya, d)!.id);
          return sum + dish.price;
        });
        final now = s.canteen.balance(Cast.maya);
        s.canteen.topUp(Cast.maya, two - now, by: Cast.anita);
        const words =
            'Lunch is ordered again for Wednesday 18 March and Thursday 19 '
            'March, but not for Friday 20 March.';
        const why = 'Not enough in the wallet.';
        String? ifBack({required bool why}) =>
            s.leave.lunchIfBack(request, from: wednesday, why: why);
        expect(ifBack(why: true), '$words $why');
        // A teacher is not told about a family's money.
        expect(ifBack(why: false), words);
        s.leave.decide(request.id, approve: false);
        expect(lunches(), [18, 19]);
        expect(
          about(s, Cast.anita, 'Leave not approved').first.body,
          endsWith('$words $why'),
        );
      });

      test('but not on a day that is off for another reason', () {
        final other = ask(s, friday, friday);
        s.leave.decide(other.id, approve: true);
        expect(
          s.leave.lunchIfBack(request, from: wednesday, why: true),
          'The 2 lunches for those days are ordered again.',
        );
        s.leave.cancel(request.id);
        expect(lunches(), [18, 19]);
        s.leave.cancel(other.id);
        expect(lunches(), [18, 19, 20]);
      });

      test('and leaves what was ordered in the meantime', () {
        final dish = s.canteen.menuOn(friday).last;
        expect(s.canteen.order(Cast.maya, friday, [dish.id]), isNull);
        s.leave.reopen(request.id);
        expect(lunches(), [18, 19, 20]);
        expect(s.canteen.orderFor(Cast.maya, friday)!.dishIds, [dish.id]);
      });
    });

    test('that ends once orders have closed says that there is no lunch', () {
      final (s, pass) = tickingSchool();
      final today = s.clock.today;
      orderFor(s, today);
      final request = ask(s, today, today);
      s.leave.decide(request.id, approve: true);
      pass(const Duration(hours: 1, minutes: 20));
      s.leave.comeBack(request.id, today, by: Cast.okafor);
      expect(s.canteen.orderFor(Cast.maya, today), isNull);
      expect(
        about(s, Cast.anita, 'is back on').single.body,
        contains('Lunch on Tuesday 17 March is still cancelled.'),
      );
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
