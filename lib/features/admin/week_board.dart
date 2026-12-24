import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'chart_paint.dart';
import 'chart_plan.dart';
import 'chart_tile.dart';

/// The week as a wall chart: five days across, seven lessons down, one tile for
/// each lesson.
///
/// Tiles turn over when what they say changes. With [onMove] set they can also
/// be picked up: press and hold one, carry it to another place and let go. The
/// two tiles change places, or the one being carried goes back with a shake.
class WeekBoard extends StatefulWidget {
  const WeekBoard({
    super.key,
    required this.plan,
    required this.lessons,
    required this.days,
    this.open = 0,
    this.openColumn = 0,
    this.marks = const {},
    this.byClass = false,
    this.onTap,
    this.picked,
    this.refusal,
    this.onMove,
    this.onHover,
  });

  final ChartPlan plan;
  final List<ChartLesson> lessons;
  final List<DateTime> days;

  /// How far the chart has opened into one day, from 0 to 1.
  final double open;
  final int openColumn;

  /// Where the tiles of the open day are heading, by lesson slot, and how solid
  /// they are when they get there.
  final Map<int, ({Rect rect, double opacity})> marks;

  /// Names classes on the tiles, for a teacher's week.
  final bool byClass;
  final void Function(ChartLesson lesson)? onTap;

  /// Lifted and waiting for someone to tap where it should go.
  final ChartLesson? picked;

  /// Why a lesson cannot go to a place, or null when it can.
  final String? Function(ChartLesson lesson, Spot to)? refusal;

  /// Moves a lesson. Returns false when it was refused.
  final bool Function(ChartLesson lesson, Spot to)? onMove;

  /// Called as a carried tile passes over places, and with nulls when it is put
  /// back where it came from.
  final void Function(ChartLesson? lesson, Spot? over)? onHover;

  @override
  State<WeekBoard> createState() => _WeekBoardState();
}

class _WeekBoardState extends State<WeekBoard> with TickerProviderStateMixin {
  /// Tiles turning over, one diagonal after another.
  late final _turn = AnimationController(vsync: this, value: 1);

  /// Tiles on their way to a new place.
  late final _travel = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 480),
  )..addStatusListener(_landed);

  /// The picked-up tile rising off the board.
  late final _lift = AnimationController(vsync: this, duration: Motion.base);

  /// A carried tile rides a little above the finger, so it can be seen.
  static const _clear = Offset(0, 16);

  static const _wait = 30;
  static const _each = 320;

  late var _at = {for (final l in widget.lessons) l.spot: l};
  var _before = <Spot, ChartLesson?>{};
  bool _started = false;

  var _from = <Spot, Offset>{};
  Spot? _dropped;
  Spot? _refused;
  final _shakes = <Spot, int>{};

  ChartLesson? _held;
  Offset _grab = Offset.zero;
  Offset _finger = Offset.zero;
  Offset _carried = Offset.zero;
  Spot? _over;
  var _shut = const <Spot>{};
  EdgeDraggingAutoScroller? _scroller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.open == 0) _turnOver({for (final s in _at.keys) s: null});
  }

  @override
  void didUpdateWidget(WeekBoard old) {
    super.didUpdateWidget(old);
    final next = {for (final l in widget.lessons) l.spot: l};
    final changed = {
      for (final s in ChartPlan.spots)
        if (!_from.containsKey(s) && !(next[s]?.looksLike(_at[s]) ?? false))
          if (next[s] != null || _at[s] != null) s: _at[s],
    };
    _at = next;
    if (changed.isNotEmpty && widget.open == 0) _turnOver(changed);
    if (old.picked?.spot != widget.picked?.spot) {
      _shut = _shutFor(widget.picked);
    }
  }

  @override
  void dispose() {
    _scroller?.stopAutoScroll();
    _turn.dispose();
    _travel.dispose();
    _lift.dispose();
    super.dispose();
  }

  void _turnOver(Map<Spot, ChartLesson?> before) {
    if (context.calm) return;
    _before = before;
    final last = before.keys.map(_delay).reduce(math.max);
    _turn
      ..duration = Duration(milliseconds: last + _each)
      ..forward(from: 0);
  }

  int _delay(Spot s) =>
      _before.length < 3 ? 0 : (s.column + s.slot - 1) * _wait;

  Set<Spot> _shutFor(ChartLesson? lesson) => {
    if (lesson != null)
      for (final s in ChartPlan.spots)
        if (s != lesson.spot && widget.refusal!(lesson, s) != null) s,
  };

  // Picking up ---------------------------------------------------------------

  void _pickUp(ChartLesson lesson, LongPressStartDetails d) {
    Haptic.tap(context);
    setState(() {
      _held = lesson;
      _grab = d.localPosition;
      _over = lesson.spot;
      _shut = _shutFor(lesson);
    });
    context.calm ? _lift.value = 1 : _lift.forward(from: 0);
    _scroller = EdgeDraggingAutoScroller(
      Scrollable.of(context),
      onScrollViewScrolled: () => _carry(_finger),
      velocityScalar: 24,
    );
    _carry(d.globalPosition);
  }

  void _carry(Offset finger) {
    final held = _held;
    if (held == null) return;
    final box = context.findRenderObject()! as RenderBox;
    final size = widget.plan.cell(held.spot).size;
    _finger = finger;
    final carried = box.globalToLocal(finger) - _grab - _clear;
    final over = widget.plan.spotAt(carried + size.center(Offset.zero));
    if (over != _over) {
      Haptic.tick(context);
      widget.onHover?.call(held, over);
    }
    setState(() {
      _carried = carried;
      _over = over;
    });
    _scroller?.startAutoScrollIfNecessary(box.localToGlobal(carried) & size);
  }

  void _letGo() {
    final held = _held;
    if (held == null) return;
    _scroller?.stopAutoScroll();
    _scroller = null;
    final to = _over;
    final from = _carried;
    _held = null;
    _over = null;
    _shut = const {};
    if (to == null || to == held.spot) {
      widget.onHover?.call(null, null);
      _glide({held.spot: from}, dropped: held.spot);
    } else {
      _move(held, to, from);
    }
  }

  /// The phone took the finger away, for a call or a notification.
  void _putBack() {
    if (_held == null) return;
    _over = _held!.spot;
    _letGo();
  }

  /// Asks for the move, then lets the tiles travel to wherever they now belong.
  void _move(ChartLesson lesson, Spot to, Offset from) {
    final home = widget.plan.cell(lesson.spot).topLeft;
    final moved = widget.onMove!(lesson, to);
    if (moved) {
      _glide({
        to: from,
        lesson.spot: widget.plan.cell(to).topLeft,
      }, dropped: to);
    } else {
      _glide(
        {if (from != home) lesson.spot: from},
        dropped: lesson.spot,
        refused: lesson.spot,
      );
    }
  }

  void _glide(Map<Spot, Offset> from, {required Spot dropped, Spot? refused}) {
    setState(() {
      _from = from;
      _dropped = dropped;
      _refused = refused;
    });
    if (from.isEmpty || context.calm) {
      _landed(AnimationStatus.completed);
    } else {
      _travel.forward(from: 0);
    }
  }

  void _landed(AnimationStatus status) {
    if (!status.isCompleted || !mounted) return;
    final refused = _refused;
    refused == null ? Haptic.tap(context) : Haptic.warn(context);
    setState(() {
      if (refused != null) _shakes[refused] = (_shakes[refused] ?? 0) + 1;
      _from = {};
      _dropped = null;
      _refused = null;
    });
  }

  // Drawing ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    // Closed up into one day, there is nothing to draw, but the state stays so
    // that the tiles do not turn over again on the way back.
    if (widget.open == 1) return const SizedBox.shrink();
    final clock = context.watch<SchoolClock>();
    final today = widget.days.indexWhere((d) => sameDay(d, clock.today));
    final slot = TimetableStore.periodAt(clock.minuteOfDay)?.slot;
    final now = today < 0 || slot == null ? null : (column: today, slot: slot);
    return SizedBox(
      height: widget.plan.height,
      child: AnimatedBuilder(
        animation: Listenable.merge([_turn, _travel, _lift]),
        builder: (context, _) {
          final held = _held?.spot ?? widget.picked?.spot;
          final top = {..._from.keys, ?now, ?_over, ?held};
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: ChartPaper(
                  plan: widget.plan,
                  today: today < 0 ? null : today,
                  now: slot,
                  empty: _held?.spot,
                  opacity: (1 - widget.open * 1.8).clamp(0, 1),
                ),
              ),
              // Whatever moves goes last, so that it passes over the rest.
              for (final s in ChartPlan.spots)
                if (!top.contains(s)) _place(s, now: false),
              for (final s in top) _place(s, now: s == now),
            ],
          );
        },
      ),
    );
  }

  Widget _place(Spot spot, {required bool now}) {
    final plan = widget.plan;
    final home = plan.cell(spot);
    final open = widget.open;
    final lesson = _at[spot];
    final held = _held?.spot == spot;
    final lifted = held || widget.picked?.spot == spot;
    var rect = home;
    var rise = held ? Motion.pop.transform(_lift.value) : (lifted ? .7 : 0.0);
    var tile = 0.0;
    var solid = 1.0;

    if (held) {
      rect = (_carried + _clear * (1 - _lift.value)) & home.size;
    } else if (_from[spot] case final from?) {
      final dropped = spot == _dropped;
      final t = (dropped ? Motion.pop : Motion.move).transform(_travel.value);
      final bow = dropped ? 0.0 : math.sin(t * math.pi) * -22;
      rect = (Offset.lerp(from, home.topLeft, t)! + Offset(0, bow)) & home.size;
      rise = dropped ? 1 - _travel.value : math.sin(t * math.pi) * .5;
    } else if (open > 0) {
      if (spot.column == widget.openColumn) {
        if (widget.marks[spot.slot] case final mark?) {
          // The first lesson leaves first and the rest follow it down. All of
          // them have landed by the time the list fades in around them.
          final t = Motion.move.transform(
            (open * 1.7 - (spot.slot - 1) * .055).clamp(0, 1),
          );
          rect = Rect.lerp(home, mark.rect, t)!;
          solid = 1 - (1 - mark.opacity) * t;
          tile = t;
        }
      } else {
        final t = Curves.easeIn.transform((open * 1.7).clamp(0, 1));
        final side = spot.column < widget.openColumn ? -1 : 1;
        rect = home.translate(side * plan.columnWidth * .8 * t, 0);
        solid = 1 - t;
      }
    }
    final shut = _shut.contains(spot);
    final over = _held != null && _over == spot && !held;
    return Positioned.fromRect(
      key: ValueKey(spot),
      rect: rect,
      child: solid <= 0
          ? const SizedBox.shrink()
          : ChartSpot(
              spot: spot,
              day: widget.days[spot.column],
              lesson: lesson,
              byClass: widget.byClass,
              shakes: _shakes[spot] ?? 0,
              rise: rise,
              solid: solid,
              shut: shut,
              over: over,
              picking: widget.picked != null && !lifted,
              onTap: _tapOn(spot, lesson),
              onPickUp: widget.onMove == null || lesson == null
                  ? null
                  : (d) => _pickUp(lesson, d),
              onCarry: _carry,
              onLetGo: _letGo,
              onPutBack: _putBack,
              child: _face(spot, home.size, tile, now: now && !held),
            ),
    );
  }

  VoidCallback? _tapOn(Spot spot, ChartLesson? lesson) {
    final picked = widget.picked;
    if (picked != null && spot != picked.spot) {
      return () => _move(picked, spot, widget.plan.cell(picked.spot).topLeft);
    }
    if (lesson == null || widget.onTap == null) return null;
    return () => widget.onTap!(lesson);
  }

  /// What a place shows, part way through turning over.
  Widget? _face(Spot spot, Size size, double open, {required bool now}) {
    ChartTile? tile(ChartLesson? lesson) => lesson == null
        ? null
        : ChartTile(
            lesson,
            size: size,
            byClass: widget.byClass,
            now: now,
            open: open,
          );
    final after = tile(_at[spot]);
    if (!_turn.isAnimating || !_before.containsKey(spot)) return after;
    final past = _turn.duration!.inMilliseconds * _turn.value - _delay(spot);
    final t = (past / _each).clamp(0.0, 1.0);
    if (t == 1) return after;
    final before = tile(_before[spot]);
    final (face, height) = switch (before) {
      null => (after, Motion.enter.transform(t)),
      _ when t < .5 => (before, 1 - Curves.easeIn.transform(t * 2)),
      _ => (after, Motion.enter.transform(t * 2 - 1)),
    };
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.diagonal3Values(1, height, 1),
      child: face,
    );
  }
}
