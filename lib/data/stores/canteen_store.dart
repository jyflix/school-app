import '../models/models.dart';
import 'directory_store.dart';
import 'inbox_store.dart';
import 'store.dart';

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
       _wallet = [...wallet];

  final DirectoryStore directory;
  final InboxStore inbox;
  final List<Dish> dishes;

  /// Weekday (1 to 5) to the ids of dishes served.
  final Map<int, List<String>> weeklyMenu;

  /// Below this, parents are nudged to top up.
  static const lowBalance = 500;

  List<MealOrder> _orders;
  List<WalletEntry> _wallet;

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

  /// Places or replaces an order. Returns why not, or null when it worked.
  ///
  /// Dishes that clash with a recorded allergy are always refused, whoever is
  /// ordering.
  String? order(String studentId, DateTime date, List<String> dishIds) {
    if (dishIds.isEmpty) return 'Pick at least one dish';
    for (final id in dishIds) {
      final unsafe = conflicts(dish(id), studentId);
      if (unsafe.isEmpty) continue;
      return '${dish(id).name} contains ${unsafe.first.toLowerCase()}, which '
          '${directory.student(studentId).firstName} is allergic to';
    }
    final total = dishIds.fold(0, (sum, id) => sum + dish(id).price);
    final previous = orderFor(studentId, date);
    if (balance(studentId) + (previous?.total ?? 0) < total) {
      return 'Not enough in the wallet';
    }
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
    if (balance(studentId) < lowBalance) {
      final s = directory.student(studentId);
      inbox.notify(
        s.guardianIds,
        kind: AlertKind.fee,
        title: "${s.firstName}'s lunch wallet is low",
        body: 'Top up so lunch is covered tomorrow.',
        link: 'canteen:$studentId',
      );
    }
    return null;
  }

  void cancelOrder(String orderId) {
    final o = _orders.where((o) => o.id == orderId).firstOrNull;
    if (o == null) return;
    commit(() {
      _refund(o);
      _orders = _orders.where((x) => x.id != orderId).toList();
    });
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
    'wallet': [for (final w in _wallet) w.toJson()],
  };

  @override
  void restore(Json json) => commit(() {
    _orders = json.list('orders', MealOrder.fromJson);
    _wallet = json.list('wallet', WalletEntry.fromJson);
  });
}
