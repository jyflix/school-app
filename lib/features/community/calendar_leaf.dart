import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// A small dated leaf that stands beside an event in a list.
class DateLeaf extends StatelessWidget {
  const DateLeaf(this.date, {super.key, required this.color});

  final DateTime date;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: Container(
        width: 46,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: context.colors.surface,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Column(
          children: [
            Container(height: 7, color: color),
            const SizedBox(height: 4),
            Text(
              '${date.day}',
              style: context.type.number.copyWith(fontSize: 19, height: 1.1),
            ),
            Text(
              context.fmt.dayName(date),
              style: context.type.caption.copyWith(fontSize: 12),
            ),
            const SizedBox(height: 5),
          ],
        ),
      ),
    ),
  );
}

/// A tear-off calendar whose leaves flip from today to [date] when it appears.
class TearOffCalendar extends StatefulWidget {
  const TearOffCalendar({super.key, required this.date, required this.color});

  final DateTime date;
  final Color color;

  @override
  State<TearOffCalendar> createState() => _TearOffCalendarState();
}

class _TearOffCalendarState extends State<TearOffCalendar>
    with SingleTickerProviderStateMixin {
  static const _maxLeaves = 7;

  late final List<DateTime> _dates;
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final today = dayOf(context.fmt.now);
    final target = dayOf(widget.date);
    final gap = target.difference(today).inHours / 24;
    final days = gap.round();
    // A date far ahead skips days, so the wait is the same either way.
    final leaves = days.clamp(0, _maxLeaves);
    _dates = [
      for (var i = 0; i < leaves; i++) addDays(today, days * i ~/ leaves),
      target,
    ];
    if (context.calm || leaves == 0) {
      _controller.value = 1;
    } else {
      _controller
        ..duration = Duration(milliseconds: 500 + leaves * 140)
        ..forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.fmt.weekday(widget.date),
    excludeSemantics: true,
    child: SizedBox(
      width: 128,
      height: 146,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final at =
              Curves.easeInOutCubic.transform(_controller.value) *
              (_dates.length - 1);
          final top = math.min(at.floor(), _dates.length - 1);
          final lift = at - top;
          return Stack(
            children: [
              // The leaves still on the block peep out below.
              for (final i in [2, 1])
                Positioned.fill(
                  top: i * 3.0,
                  bottom: -i * 3.0,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: i * 3.0),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Color.lerp(
                          context.colors.surface,
                          context.colors.ink,
                          .05 * i,
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
              if (top + 1 < _dates.length)
                Positioned.fill(child: _Leaf(_dates[top + 1])),
              Positioned.fill(
                child: Transform(
                  alignment: Alignment.topCenter,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, .0016)
                    ..rotateX(lift * math.pi / 2),
                  child: _Leaf(_dates[top], lift: lift),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: _Binding(widget.color),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _Leaf extends StatelessWidget {
  const _Leaf(this.date, {this.lift = 0});

  final DateTime date;

  /// How far it has been lifted, 0 to 1. A lifted leaf is in shadow.
  final double lift;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    return MediaQuery.withNoTextScaling(
      child: Container(
        padding: const EdgeInsets.only(top: 24),
        decoration: BoxDecoration(
          color: Color.lerp(p.surface, p.ink, lift * .16),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              context.fmt.month(date),
              style: type.caption.copyWith(color: p.inkSoft, fontSize: 14),
            ),
            Text('${date.day}', style: type.figure.copyWith(fontSize: 56)),
            const SizedBox(height: 2),
            Text(
              context.fmt.weekday(date).split(' ').first,
              style: type.label.copyWith(fontSize: 14.5),
            ),
          ],
        ),
      ),
    );
  }
}

/// The strip and two rings that hold the leaves.
class _Binding extends StatelessWidget {
  const _Binding(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    height: 20,
    decoration: BoxDecoration(
      color: color,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        for (var i = 0; i < 2; i++)
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: context.colors.canvas,
              shape: BoxShape.circle,
            ),
          ),
      ],
    ),
  );
}
