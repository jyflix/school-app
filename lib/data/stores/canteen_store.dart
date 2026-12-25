import 'package:intl/intl.dart';

import '../models/models.dart';
import 'directory_store.dart';
import 'inbox_store.dart';
import 'store.dart';
import 'timetable_store.dart';

/// A dish and what is in it that someone must not have.
typedef DishClash = ({Dish dish, List<String> allergens});

/// The lunch menu, orders and each student's canteen wallet.
class CanteenStore extends SchoolStore {
  CanteenStore(
    super.clock, {
    required this.directory,
    required this.inbox,
    required this.dishes,
    required this.weeklyMenu,
    required List<MealOrder> orders,
    required List<WalletEntry> wallet,
  }) : _orders = [...orders],
       _wallet = [...wallet] {
    directory.addListener(_followStudents);
  }

  final DirectoryStore directory;
  final InboxStore inbox;
  final List<Dish> dishes;

  /// Weekday (1 to 5) to the ids of dishes served.
  final Map<int, List<String>> weeklyMenu;

  /// Below this, parents are nudged to top up.
  static const lowBalance = 500;

  static final _lunch = TimetableStore.bells.firstWhere(
    (b) => b.kind == PeriodKind.lunch,
  );

  /// When lunch is served, in minutes of the day. Orders for the day close then.
  static final closesAt = _lunch.start;

  List<MealOrder> _orders;
  List<WalletEntry> _wallet;

  /// Lunches of students who have left, in case they come back.
  List<MealOrder> _onHold = [];

  Dish dish(String id) => dishes.firstWhere((d) => d.id == id);

  List<Dish> menuOn(DateTime date) => [
    for (final id in weeklyMenu[date.weekday] ?? const <String>[]) dish(id),
  ];

  /// Allergens in a dish that this student must avoid.
  List<String> conflicts(Dish dish, String studentId) => directory
      .student(studentId)
      .allergies
      .where(
        (a) => dish.contains.any((c) => c.toLowerCase() == a.toLowerCase()),
      )
      .toList();

  /// What a student must not have in something already ordered. Allergies can
  /// be added after the order.
  List<DishClash> clashes(MealOrder order) => [
    for (final id in order.dishIds)
      if (conflicts(dish(id), order.studentId) case final found
          when found.isNotEmpty)
        (dish: dish(id), allergens: found),
  ];

  /// Whether lunch for a date can still be ordered, changed or cancelled.
  bool isOpen(DateTime date) =>
      isSchoolDay(date) &&
      (dayOf(date).isAfter(clock.today) ||
          (sameDay(date, clock.today) && clock.minuteOfDay < closesAt));

  /// Whether the lunch of a date has been eaten.
  bool isOver(DateTime date) =>
      dayOf(date).isBefore(clock.today) ||
      (sameDay(date, clock.today) && clock.minuteOfDay >= _lunch.end);

  int balance(String studentId) => _wallet
      .where((w) => w.studentId == studentId)
      .fold(0, (sum, w) => sum + w.amount);

  /// Newest first.
  List<WalletEntry> historyFor(String studentId) =>
      _wallet.where((w) => w.studentId == studentId).toList()
        ..sort((a, b) => b.at.compareTo(a.at));

  MealOrder? orderFor(String studentId, DateTime date) => _orders
      .where((o) => o.studentId == studentId && sameDay(o.date, date))
      .firstOrNull;

  /// Everyone's orders for a date.
  List<MealOrder> ordersOn(DateTime date) => [
    for (final o in _orders)
      if (sameDay(o.date, date)) o,
  ];

  /// How many of each dish the kitchen needs on a date.
  Map<Dish, int> kitchenCount(DateTime date) {
    final counts = <Dish, int>{};
    for (final o in _orders.where((o) => sameDay(o.date, date))) {
      for (final id in o.dishIds) {
        counts[dish(id)] = (counts[dish(id)] ?? 0) + 1;
      }
    }
    return counts;
  }

  int _price(List<String> dishIds) =>
      dishIds.fold(0, (sum, id) => sum + dish(id).price);

  /// Why a lunch cannot be ordered, or null when it can. Others that are
  /// ordered first may have [spent] some of the wallet by then.
  ///
  /// Dishes that clash with a recorded allergy are always refused, whoever is
  /// ordering.
  String? whyNot(
    String studentId,
    DateTime date,
    List<String> dishIds, {
    int spent = 0,
  }) {
    if (dishIds.isEmpty) return 'Pick at least one dish';
    if (!isOpen(date)) return 'Orders for that day have closed';
    for (final id in dishIds) {
      final unsafe = conflicts(dish(id), studentId);
      if (unsafe.isEmpty) continue;
      return '${dish(id).name} contains ${unsafe.first.toLowerCase()}, which '
          '${directory.student(studentId).firstName} is allergic to';
    }
    final back = orderFor(studentId, date)?.total ?? 0;
    return balance(studentId) - spent + back < _price(dishIds)
        ? 'Not enough in the wallet'
        : null;
  }

  /// Places or replaces an order. Returns [whyNot], or null when it worked.
  String? order(String studentId, DateTime date, List<String> dishIds) {
    final problem = whyNot(studentId, date, dishIds);
    if (problem != null) return problem;
    final total = _price(dishIds);
    final previous = orderFor(studentId, date);
    final before = balance(studentId);
    commit(() {
      if (previous != null) _refund(previous);
      _orders = [
        ..._orders.where((o) => o.id != previous?.id),
        MealOrder(
          id: newId('meal'),
          studentId: studentId,
          date: dayOf(date),
          dishIds: dishIds,
          total: total,
        ),
      ];
      _wallet = [
        ..._wallet,
        WalletEntry(
          studentId: studentId,
          label: 'Lunch order',
          amount: -total,
          at: now,
        ),
      ];
    });
    // Said once, not with every order from then on.
    if (before >= lowBalance && balance(studentId) < lowBalance) {
      final s = directory.student(studentId);
      inbox.notify(
        s.guardianIds,
        kind: AlertKind.fee,
        title: "${s.firstName}'s lunch wallet is low",
        body: 'Top up so the next lunch is covered.',
        link: 'canteen:$studentId',
        about: _walletOf(studentId),
      );
    }
    return null;
  }

  /// Cancels a lunch and pays it back. False once orders for it have closed.
  bool cancelOrder(String orderId) {
    final o = _orders.where((o) => o.id == orderId).firstOrNull;
    if (o == null || !isOpen(o.date)) return false;
    _cancel([o]);
    return true;
  }

  /// Nothing is cooked for a student who has left, and what was paid goes back
  /// to the wallet. If they return, so does what can still be cooked.
  void _followStudents() {
    bool here(MealOrder o) => directory.student(o.studentId).active;
    final gone = _orders.where((o) => !here(o) && isOpen(o.date)).toList();
    final back = _onHold.where(here).toList();
    if (gone.isEmpty && back.isEmpty) return;
    commit(() => _onHold = [..._onHold.where((o) => !here(o)), ...gone]);
    if (gone.isNotEmpty) _cancel(gone);
    for (final o in back) {
      if (orderFor(o.studentId, o.date) == null) {
        order(o.studentId, o.date, o.dishIds);
      }
    }
  }

  /// Cancels every lunch a student has coming that is still open, or only those
  /// [on] some days. Returns them.
  List<MealOrder> cancelAhead(
    String studentId, {
    bool Function(DateTime day)? on,
  }) {
    final found = [
      for (final o in _orders)
        if (o.studentId == studentId &&
            isOpen(o.date) &&
            (on == null || on(o.date)))
          o,
    ];
    _cancel(found);
    return found;
  }

  void _cancel(List<MealOrder> orders) {
    commit(() {
      orders.forEach(_refund);
      _orders = _orders.where((o) => !orders.contains(o)).toList();
    });
    for (final o in orders) {
      _walletFilled(o.studentId);
    }
  }

  /// Looks again at what a student has ordered from today on. Called when their
  /// allergies change.
  ///
  /// A lunch they must not have is cancelled and paid back. Once orders have
  /// closed it is on its way to a plate, so the family and the front desk are
  /// told instead, for as long as lunch lasts.
  void recheck(String studentId) {
    final student = directory.student(studentId);
    final cancelled = <MealOrder>[];
    for (final o in _orders) {
      if (o.studentId != studentId || o.date.isBefore(clock.today)) continue;
      if (clashes(o).isEmpty) {
        inbox.withdraw(o.id);
      } else if (isOpen(o.date)) {
        cancelled.add(o);
      } else if (!isOver(o.date)) {
        _warn(student, o);
      }
    }
    if (cancelled.isEmpty) return;
    cancelled.sort((a, b) => a.date.compareTo(b.date));
    final days = inWords([
      for (final o in cancelled) DateFormat('EEEE d MMMM').format(o.date),
    ]);
    final what = _allergens(cancelled.expand(clashes));
    _cancel(cancelled);
    final one = cancelled.length == 1;
    for (final (ids, title) in [
      (
        student.guardianIds,
        one
            ? "${student.firstName}'s lunch was cancelled"
            : '${cancelled.length} lunches for ${student.firstName} were '
                  'cancelled',
      ),
      (
        [studentId],
        one
            ? 'Your lunch was cancelled'
            : '${cancelled.length} of your lunches were cancelled',
      ),
    ]) {
      inbox.notify(
        ids,
        kind: AlertKind.health,
        title: title,
        body:
            'What was ordered for $days contains $what. The money is back in '
            'the wallet, so you can choose something else.',
        link: ids.contains(studentId) ? 'canteen' : 'canteen:$studentId',
      );
    }
  }

  void _warn(Student student, MealOrder order) {
    final found = clashes(order);
    final name = student.firstName;
    final what =
        '${inWords([for (final c in found) c.dish.name])} '
        '${found.length == 1 ? 'contains' : 'contain'} ${_allergens(found)}';
    final desk = directory.firstWithRole(Role.frontDesk).id;
    if (inbox
        .forPerson(desk)
        .any((a) => a.about == order.id && a.body.startsWith(what))) {
      return;
    }
    inbox.withdraw(order.id);
    for (final (ids, title, body, link) in [
      (
        student.guardianIds,
        "Check $name's lunch today",
        '$what, which $name is allergic to. Orders have closed, so speak to '
            'the front desk.',
        'canteen:${student.id}',
      ),
      (
        [student.id],
        'Do not eat the lunch you ordered',
        '$what, which you are allergic to. Ask at the front desk for '
            'something else.',
        'canteen',
      ),
      (
        [desk],
        "Stop ${student.name}'s lunch today",
        '$what, which $name in ${student.classId} is allergic to. It was '
            'ordered before the school knew.',
        'canteen',
      ),
    ]) {
      inbox.notify(
        ids,
        kind: AlertKind.health,
        title: title,
        body: body,
        link: link,
        about: order.id,
      );
    }
  }

  static String _allergens(Iterable<DishClash> clashes) => inWords(
    {
      for (final c in clashes)
        for (final a in c.allergens) a.toLowerCase(),
    }.toList(),
  );

  static String _walletOf(String studentId) => 'wallet/$studentId';

  /// Takes back that a wallet is low, once it is not.
  void _walletFilled(String studentId) {
    if (balance(studentId) >= lowBalance) {
      inbox.withdraw(_walletOf(studentId));
    }
  }

  void _refund(MealOrder o) => _wallet = [
    ..._wallet,
    WalletEntry(
      studentId: o.studentId,
      label: 'Refund',
      amount: o.total,
      at: now,
    ),
  ];

  void topUp(String studentId, int amount, {required String by}) {
    commit(
      () => _wallet = [
        ..._wallet,
        WalletEntry(
          studentId: studentId,
          label: 'Top-up from ${directory.nameOf(by)}',
          amount: amount,
          at: now,
        ),
      ],
    );
    _walletFilled(studentId);
    inbox.notify(
      [studentId],
      kind: AlertKind.fee,
      title: 'Your lunch wallet was topped up',
      body: 'Thank ${directory.person(by).firstName} later.',
      link: 'canteen',
    );
  }

  @override
  String get key => 'canteen';

  @override
  Json toJson() => {
    'orders': [for (final o in _orders) o.toJson()],
    'onHold': [for (final o in _onHold) o.toJson()],
    'wallet': [for (final w in _wallet) w.toJson()],
  };

  @override
  void restore(Json json) => commit(() {
    _orders = json.list('orders', MealOrder.fromJson);
    _onHold = json.list('onHold', MealOrder.fromJson);
    _wallet = json.list('wallet', WalletEntry.fromJson);
  });
}
