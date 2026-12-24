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
class LunchPage extends StatefulWidget {
  const LunchPage({super.key, this.studentId});

  /// The child to show, when a notification is about one of them.
  final String? studentId;

  @override
  State<LunchPage> createState() => _LunchPageState();
}

class _LunchPageState extends State<LunchPage> {
  /// Whether the child from the link has been made the one the app is about.
  late bool _arrived = widget.studentId == null;

  @override
  void initState() {
    super.initState();
    if (_arrived) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final session = context.read<SessionStore>();
      if (session.role == Role.parent && _mine(session).isNotEmpty) {
        session.pickChild(widget.studentId!);
      }
      setState(() => _arrived = true);
    });
  }

  /// The student from the link, if this person may order for them.
  Iterable<Student> _mine(SessionStore session) =>
      (session.role == Role.parent
              ? context.read<DirectoryStore>().childrenOf(session.me.id)
              : [session.focusStudent])
          .where((s) => s.id == widget.studentId);

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionStore>();
    if (session.role == Role.admin || session.role == Role.frontDesk) {
      return const KitchenPage();
    }
    if (widget.studentId != null && _mine(session).isEmpty) {
      return const PageFrame(
        title: 'Lunch',
        children: [
          EmptyState(
            title: 'No lunch to show here',
            message: 'This link is about a student who is not on your account.',
            moment: 1.25,
          ),
        ],
      );
    }
    return OrderLunchPage(
      _arrived ? session.focusStudent : _mine(session).first,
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

  /// Where each dish stands on the menu of a day, and on the tray. Two menus are
  /// on screen for a moment when the student or the day changes, so every menu
  /// has keys of its own.
  final _onMenu = <(String, DateTime, String), GlobalKey>{};
  final _onTray = <String, GlobalKey>{};
  final _hops = <_Hop>[];
  int _lands = 0;

  GlobalKey Function(Dish) _menuKeys(DateTime day) {
    final student = widget.student.id;
    return (d) => _onMenu.putIfAbsent((student, day, d.id), GlobalKey.new);
  }

  GlobalKey _trayKey(Dish d) => _onTray.putIfAbsent(d.id, GlobalKey.new);

  @override
  void didUpdateWidget(OrderLunchPage old) {
    super.didUpdateWidget(old);
    if (old.student.id != widget.student.id) _hops.clear();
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
    // Rebuilds when lunch starts, which is when today's orders close.
    context.select((SchoolClock c) => canteen.isOpen(c.today));
    // A lunch the child must not eat comes before choosing the next one.
    final unsafe = switch (canteen.orderFor(student.id, today)) {
      final o? => canteen.clashes(o).isNotEmpty,
      null => false,
    };
    final first = canteen.isOpen(today) || unsafe
        ? today
        : nextSchoolDay(today);
    final week = schoolWeek(first);
    final day = week.contains(_day) ? _day! : first;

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

    return Stack(
      children: [
        PageFrame(
          title: 'Lunch',
          bottom: LunchTrayBar(
            student: student,
            day: day,
            order: order,
            canChange: can,
            closed: day == today && !can,
            dishes: [for (final id in tray) canteen.dish(id)],
            tray: Tray(
              dishes: [for (final id in tray) canteen.dish(id)],
              placeOf: _trayKey,
              inTheAir: joining,
              lands: _lands,
              onTake: can ? (d) => _toggle(day, d, tray) : null,
              hint: can ? 'Tap a dish to put it on the tray' : null,
            ),
            onDone: () => setState(() => _drafts.remove((student.id, day))),
          ),
          children: [
            const ChildSwitch(),
            LunchWallet(student),
            const SizedBox(height: 14),
            DayStrip(
              days: week,
              value: day,
              onChanged: (d) => setState(() {
                _day = dayOf(d);
                _hops.clear();
              }),
              marked: (d) => switch (canteen.orderFor(student.id, d)) {
                final o? => canteen.clashes(o).isEmpty,
                null => false,
              },
            ),
            _DayNote(
              day,
              today: day == today,
              ordered: order != null,
              open: can,
            ),
            AnimatedSwitcher(
              duration: context.motion(Motion.base),
              switchInCurve: Motion.enter,
              switchOutCurve: Motion.exit,
              layoutBuilder: (current, previous) => Stack(
                alignment: Alignment.topCenter,
                children: [...previous, ?current],
              ),
              child: LunchMenu(
                key: ValueKey((student.id, day)),
                student: student,
                day: day,
                placeOf: _menuKeys(day),
                onTray: {...tray, ...leaving},
                onToggle: can ? (d) => _toggle(day, d, tray) : null,
              ),
            ),
          ],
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
  }
}

/// How long the chosen day can still be ordered or changed.
class _DayNote extends StatelessWidget {
  const _DayNote(
    this.day, {
    required this.today,
    required this.ordered,
    required this.open,
  });

  final DateTime day;
  final bool today;
  final bool ordered;
  final bool open;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final text = switch ((today, ordered)) {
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
