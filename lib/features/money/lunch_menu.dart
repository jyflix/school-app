import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'bits.dart';
import 'dish_art.dart';

/// What the canteen serves on one day, by kind.
class LunchMenu extends StatelessWidget {
  const LunchMenu({
    super.key,
    required this.student,
    required this.day,
    required this.placeOf,
    required this.onTray,
    required this.onToggle,
  });

  final Student student;
  final DateTime day;

  /// The key of a dish's place on the menu, so it can hop from there.
  final GlobalKey Function(Dish dish) placeOf;

  /// Dishes that have left the menu.
  final Set<String> onTray;

  /// Null when this day can no longer be changed.
  final ValueChanged<Dish>? onToggle;

  static const _kinds = {
    DishKind.main: 'Mains',
    DishKind.side: 'Sides',
    DishKind.drink: 'Drinks',
    DishKind.treat: 'Treats',
  };

  @override
  Widget build(BuildContext context) {
    final canteen = context.watch<CanteenStore>();
    final menu = canteen.menuOn(day);
    if (menu.isEmpty) {
      return EmptyState(
        title: 'No lunch this day',
        message: 'The canteen is closed on ${context.fmt.weekday(day)}.',
        moment: 1.25,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final MapEntry(key: kind, value: name) in _kinds.entries)
          if (menu.any((d) => d.kind == kind))
            Section(
              title: name,
              top: 20,
              child: Rows(
                indent: _DishRow.indentIn(context),
                children: [
                  for (final d in menu)
                    if (d.kind == kind)
                      _DishRow(
                        d,
                        student: student,
                        avoid: canteen.conflicts(d, student.id),
                        place: placeOf(d),
                        chosen: onTray.contains(d.id),
                        onTap: onToggle == null ? null : () => onToggle!(d),
                      ),
                ],
              ),
            ),
      ],
    );
  }
}

/// `Contains peanuts and gluten`.
String containsLine(Dish dish) => dish.contains.isEmpty
    ? 'No allergens listed'
    : 'Contains '
          '${Fmt.list([for (final c in dish.contains) c.toLowerCase()])}';

/// `Satay noodles contains peanuts`.
String clashLine(List<DishClash> clashes) =>
    '${Fmt.list([for (final c in clashes) c.dish.name])} '
    '${clashes.length == 1 ? 'contains' : 'contain'} '
    '${Fmt.list({for (final c in clashes) ...c.allergens.map((a) => a.toLowerCase())}.toList())}';

class _DishRow extends StatefulWidget {
  const _DishRow(
    this.dish, {
    required this.student,
    required this.avoid,
    required this.place,
    required this.chosen,
    required this.onTap,
  });

  final Dish dish;
  final Student student;

  /// What is in it that this student must not have.
  final List<String> avoid;
  final GlobalKey place;
  final bool chosen;
  final VoidCallback? onTap;

  /// Large text needs the room more than the picture does.
  static bool _tight(BuildContext context) => textRoom(context) < 270;
  static double _artIn(BuildContext context) => _tight(context) ? 58 : 84;
  static double _gapIn(BuildContext context) => _tight(context) ? 12 : 16;

  /// Where the words start.
  static double indentIn(BuildContext context) =>
      _artIn(context) + _gapIn(context);

  @override
  State<_DishRow> createState() => _DishRowState();
}

class _DishRowState extends State<_DishRow> {
  int _refused = 0;

  void _tap() {
    if (widget.avoid.isEmpty) return widget.onTap!();
    Haptic.warn(context);
    setState(() => _refused++);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final dish = widget.dish;
    final blocked = widget.avoid.isNotEmpty;
    final tight = _DishRow._tight(context);
    final price = Text(
      context.fmt.money(dish.price),
      style: type.number.copyWith(color: blocked ? p.inkFaint : null),
    );
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          _Place(
            dish,
            place: widget.place,
            gone: widget.chosen,
            faded: blocked,
          ),
          SizedBox(width: _DishRow._gapIn(context)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WholeWords(
                  dish.name,
                  style: type.row.copyWith(color: blocked ? p.inkSoft : null),
                ),
                if (tight) price,
                if (blocked)
                  StatusLine(
                    '${widget.student.firstName} is allergic to '
                    '${Fmt.list([for (final a in widget.avoid) a.toLowerCase()])}',
                    icon: Symbols.block_rounded,
                    tone: Tone.bad,
                  )
                else if (dish.vegetarian && dish.kind != DishKind.drink)
                  const StatusLine(
                    'Vegetarian',
                    icon: Symbols.eco_rounded,
                    tone: Tone.good,
                  ),
                if (dish.contains.isNotEmpty || dish.kind != DishKind.drink)
                  Text(containsLine(dish), style: type.small),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 6,
            children: [
              if (!tight) price,
              if (widget.onTap != null && !blocked)
                _AddMark(added: widget.chosen),
            ],
          ),
        ],
      ),
    );
    if (widget.onTap == null) return MergeSemantics(child: row);
    return Shake(
      trigger: _refused,
      child: Pressable(
        onTap: _tap,
        selected: widget.chosen,
        dip: .985,
        haptic: !blocked,
        child: row,
      ),
    );
  }
}

/// Where a dish stands on the menu, and the ring it leaves behind when it is on
/// the tray.
class _Place extends StatelessWidget {
  const _Place(
    this.dish, {
    required this.place,
    required this.gone,
    required this.faded,
  });

  final Dish dish;
  final GlobalKey place;
  final bool gone;
  final bool faded;

  @override
  Widget build(BuildContext context) {
    final width = _DishRow._artIn(context);
    return SizedBox(
      key: place,
      width: width,
      height: width * .8,
      child: gone
          ? CustomPaint(painter: _RingPainter(context.colors.accent))
          : Opacity(
              opacity: faded ? .38 : 1,
              child: DishArt(dish, width: width),
            ),
    );
  }
}

/// The faint oval a plate leaves on a counter.
class _RingPainter extends CustomPainter {
  const _RingPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final ring = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * .84),
      width: size.width * .72,
      height: size.height * .24,
    );
    final edge = (Path()..addOval(ring)).computeMetrics().first;
    const dashes = 18;
    final step = edge.length / dashes;
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: .55);
    for (var i = 0; i < dashes; i++) {
      canvas.drawPath(edge.extractPath(i * step, (i + .5) * step), pen);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.color != color;
}

/// A plus that turns into a tick.
class _AddMark extends StatelessWidget {
  const _AddMark({required this.added});

  final bool added;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return AnimatedContainer(
      duration: context.motion(Motion.base),
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: added ? p.accent : p.wash,
      ),
      child: AnimatedSwitcher(
        duration: context.motion(Motion.base),
        transitionBuilder: (child, t) =>
            ScaleTransition(scale: t, child: child),
        child: Icon(
          added ? Symbols.check_rounded : Symbols.add_rounded,
          key: ValueKey(added),
          size: 20,
          weight: 700,
          color: added ? p.onAccent : (p.isDark ? p.ink : p.accent),
        ),
      ),
    );
  }
}
