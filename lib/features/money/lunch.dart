import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/child_switch.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'kitchen.dart';
import 'lunch_menu.dart';
import 'lunch_tray_bar.dart';
import 'tray.dart';
import 'wallet.dart';

/// Lunch. Families choose it; the front desk and the principal see what the
/// kitchen has to cook.
class LunchPage extends StatelessWidget {
  const LunchPage({super.key, this.studentId});

  /// The child to show, when a notification is about one of them.
  final String? studentId;

  @override
  Widget build(BuildContext context) {
    final role = context.watch<SessionStore>().role;
    if (role == Role.admin || role == Role.frontDesk) {
      return const KitchenPage();
    }
    return StudentScope(
      id: studentId,
      title: 'Lunch',
      builder: (context, student) => OrderLunchPage(student),
    );
  }
}

/// Choosing lunch for one student: the week, the day's menu, and a tray that
/// fills up at the bottom.
class OrderLunchPage extends StatefulWidget {
  const OrderLunchPage(this.student, {super.key});

  final Student student;

  @override
  State<OrderLunchPage> createState() => _OrderLunchPageState();
}

/// A dish between the menu and the tray.
class _Hop {
  _Hop(this.dish, {required this.from, required this.joining});

  final Dish dish;
  final Rect from;

  /// Onto the tray, or back to the menu.
  final bool joining;
}

class _OrderLunchPageState extends State<OrderLunchPage> {
  DateTime? _day;

  /// Trays being filled but not ordered yet, by student and day.
  final _drafts = <(String, DateTime), List<String>>{};

  /// How many times another menu has been turned to.
  int _turns = 0;

  /// Where each dish stands on the menu of a day, and on the tray. Two menus are
  /// on screen for a moment when the day changes, even two of the same day for
  /// someone who goes there and back, so every menu has keys of its own.
  final _onMenu = <(String, DateTime, int, String), GlobalKey>{};
  final _onTray = <String, GlobalKey>{};
  final _hops = <_Hop>[];
  int _lands = 0;

  GlobalKey Function(Dish) _menuKeys(DateTime day) {
    final (student, turn) = (widget.student.id, _turns);
    return (d) =>
        _onMenu.putIfAbsent((student, day, turn, d.id), GlobalKey.new);
  }

  GlobalKey _trayKey(Dish d) => _onTray.putIfAbsent(d.id, GlobalKey.new);

  @override
  void didUpdateWidget(OrderLunchPage old) {
    super.didUpdateWidget(old);
    if (old.student.id != widget.student.id) _turn();
  }

  /// Turns to another menu. What was on its way to this one's tray stays behind.
  void _turn() {
    _turns++;
    _hops.clear();
  }

  void _toggle(DateTime day, Dish dish, List<String> tray) {
    final joining = !tray.contains(dish.id);
    final from = rectOf(joining ? _menuKeys(day)(dish) : _trayKey(dish));
    setState(() {
      _drafts[(widget.student.id, day)] = joining
          ? [...tray, dish.id]
          : [
              for (final id in tray)
                if (id != dish.id) id,
            ];
      if (from != null && !context.calm) {
        _hops
          ..removeWhere((h) => h.dish.id == dish.id)
          ..add(_Hop(dish, from: from, joining: joining));
      }
    });
  }

  /// Every tray that is filled, changed or emptied, but not ordered that way.
  /// They can be for more than one child.
  List<LunchTray> _changed(CanteenStore canteen) => [
    for (final MapEntry(key: (id, day), value: dishes) in _drafts.entries)
      if ((
            studentId: id,
            day: day,
            dishes: [for (final d in dishes) canteen.dish(d)],
            order: canteen.orderFor(id, day),
          )
          case final tray when tray.isChanged)
        tray,
  ]..sort((a, b) => a.day.compareTo(b.day));

  /// What becomes of trays for today that were not ordered in time.
  String? _tooLate(List<LunchTray> trays) {
    if (trays.isEmpty) return null;
    final own = trays.first.studentId == context.read<SessionStore>().me.id;
    final directory = context.read<DirectoryStore>();
    String name(LunchTray t) => directory.student(t.studentId).firstName;
    final without = [
      for (final t in trays)
        if (t.order == null) name(t),
    ];
    final left = Fmt.list([
      if (without.isNotEmpty)
        '${own ? 'you' : Fmt.list(without)} '
            '${own || without.length > 1 ? 'have' : 'has'} no lunch today',
      for (final t in trays)
        if (t.order != null)
          "${own ? 'your' : "${name(t)}'s"} lunch stays as it was ordered",
    ]);
    return 'Orders for today closed at '
        '${context.fmt.minute(CanteenStore.closesAt)}, so $left.';
  }

  Future<void> _ask(List<LunchTray> unsent) async {
    final me = context.read<SessionStore>().me;
    final directory = context.read<DirectoryStore>();
    final left = <(String, String), List<String>>{};
    for (final t in unsent) {
      final whose = t.studentId == me.id
          ? 'Your'
          : "${directory.student(t.studentId).firstName}'s";
      final undone = t.order == null
          ? 'ordered'
          : t.dishes.isEmpty
          ? 'cancelled'
          : 'changed';
      (left[(whose, undone)] ??= []).add(context.fmt.dayInline(t.day));
    }
    final leave = await confirm(
      context,
      title: 'Leave without finishing?',
      message: [
        for (final MapEntry(key: (whose, undone), value: days) in left.entries)
          '$whose lunch for ${Fmt.list(days)} is not $undone yet.',
      ].join(' '),
      action: 'Leave',
      cancel: 'Keep choosing',
      danger: true,
    );
    if (leave && mounted) Navigator.pop(context);
  }

  void _land(_Hop hop) => setState(() {
    _hops.remove(hop);
    if (!hop.joining) return;
    _lands++;
    Haptic.tap(context);
  });

  @override
  Widget build(BuildContext context) {
    final canteen = context.watch<CanteenStore>();
    final student = widget.student;
    final today = context.select((SchoolClock c) => c.today);
    // Rebuilds when lunch starts, which is when today's orders close, and when
    // it is over.
    context.select(
      (SchoolClock c) => (canteen.isOpen(c.today), canteen.isOver(c.today)),
    );
    // A lunch the child must not eat comes before choosing the next one.
    final unsafe = switch (canteen.orderFor(student.id, today)) {
      final o? => !canteen.isOver(today) && canteen.clashes(o).isNotEmpty,
      null => false,
    };
    final first = canteen.isOpen(today) || unsafe
        ? today
        : nextSchoolDay(today);
    final week = schoolWeek(first);

    final changed = _changed(canteen);
    // Lost on leaving.
    final unsent = [
      for (final t in changed)
        if (canteen.isOpen(t.day)) t,
    ];
    // Lost already, because orders for today have closed.
    final missed = [
      for (final t in changed)
        if (t.day == today && !canteen.isOpen(today)) t,
    ];
    final day = week.contains(_day)
        ? _day!
        // The menu they were choosing from stays when it closes.
        : missed.isNotEmpty && week.contains(today)
        ? today
        : first;

    final mine = [
      for (final t in unsent)
        if (t.studentId == student.id) t,
    ];
    final order = canteen.orderFor(student.id, day);
    final can = canteen.isOpen(day);
    final tray =
        (can ? _drafts[(student.id, day)] : null) ??
        order?.dishIds ??
        const <String>[];
    final leaving = {
      for (final h in _hops)
        if (!h.joining) h.dish.id,
    };
    final joining = {
      for (final h in _hops)
        if (h.joining) h.dish.id,
    };

    final page = Stack(
      children: [
        PageFrame(
          title: 'Lunch',
          bottom: LunchTrayBar(
            student: student,
            day: day,
            order: order,
            canChange: can,
            closed: day == today && !can,
            tooLate: _tooLate(missed),
            dishes: [for (final id in tray) canteen.dish(id)],
            others: [
              for (final t in mine)
                if (t.day != day && t.dishes.isNotEmpty) t,
            ],
            tray: Tray(
              dishes: [for (final id in tray) canteen.dish(id)],
              placeOf: _trayKey,
              inTheAir: joining,
              lands: _lands,
              onTake: can ? (d) => _toggle(day, d, tray) : null,
              hint: can ? 'Tap a dish to put it on the tray' : null,
            ),
            onDone: (d) => setState(() => _drafts.remove((student.id, d))),
          ),
          children: slideToChild(student, [
            const ChildSwitch(),
            LunchWallet(student),
            const SizedBox(height: 14),
            DayStrip(
              days: week,
              value: day,
              onChanged: (d) => setState(() {
                if (!sameDay(d, day)) _turn();
                _day = dayOf(d);
              }),
              marked: (d) => switch (canteen.orderFor(student.id, d)) {
                final o? => canteen.clashes(o).isEmpty,
                null => false,
              },
              begun: (d) => mine.any((t) => sameDay(t.day, d)),
            ),
            _DayNote(
              student,
              day,
              today: day == today,
              ordered: order != null,
              open: can,
            ),
            AnimatedSwitcher(
              // The page slides over to another child, and their menu with it.
              // Only the menus of two days fade into each other.
              key: ValueKey(student.id),
              duration: context.motion(Motion.base),
              switchInCurve: Motion.enter,
              switchOutCurve: Motion.exit,
              transitionBuilder: crossFade,
              layoutBuilder: (current, previous) => Stack(
                alignment: Alignment.topCenter,
                children: [...previous, ?current],
              ),
              child: LunchMenu(
                key: ValueKey((student.id, day, _turns)),
                student: student,
                day: day,
                placeOf: _menuKeys(day),
                onTray: {...tray, ...leaving},
                onToggle: can ? (d) => _toggle(day, d, tray) : null,
              ),
            ),
          ]),
        ),
        for (final h in _hops)
          DishHop(
            h.dish,
            key: ObjectKey(h),
            from: h.from,
            to: () =>
                rectOf(h.joining ? _trayKey(h.dish) : _menuKeys(day)(h.dish)),
            onLand: () => _land(h),
          ),
      ],
    );
    return PopScope(
      canPop: unsent.isEmpty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _ask(unsent);
      },
      child: page,
    );
  }
}

/// How long the chosen day can still be ordered or changed, or that the student
/// will not be there.
class _DayNote extends StatelessWidget {
  const _DayNote(
    this.student,
    this.day, {
    required this.today,
    required this.ordered,
    required this.open,
  });

  final Student student;
  final DateTime day;
  final bool today;
  final bool ordered;
  final bool open;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final own = context.watch<SessionStore>().me.id == student.id;
    final off =
        context.watch<AttendanceStore>().standing(student.id, day) ==
        AttendanceMark.excused;
    final text = switch ((today, ordered)) {
      _ when off =>
        own
            ? 'You have this day off.'
            : '${student.firstName} has this day off.',
      (true, false) =>
        'Order by ${fmt.minute(CanteenStore.closesAt)}. You can change it '
            'until then.',
      (true, true) =>
        'Change or cancel it by ${fmt.minute(CanteenStore.closesAt)}.',
      (_, true) => 'Change or cancel it any time before ${fmt.dayInline(day)}.',
      _ => null,
    };
    return Unfold(
      open: open && text != null,
      child: Container(
        alignment: AlignmentDirectional.centerStart,
        padding: const EdgeInsets.only(top: 12),
        child: Text(text ?? '', style: context.type.small),
      ),
    );
  }
}
