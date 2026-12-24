import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'envelope.dart';

/// Payday: one envelope running down the list of people, faster and faster,
/// until it drops into the strip at the bottom of the page.
///
/// The money has already moved when this starts. It only shows what happened, so
/// leaving halfway changes nothing.
class PayRun {
  PayRun(TickerProvider vsync) : clock = AnimationController(vsync: vsync) {
    clock.addListener(_follow);
  }

  final AnimationController clock;
  final scroll = ScrollController();

  /// How many people the envelope has passed.
  final passed = ValueNotifier(0);

  /// Whether the envelope is in the strip.
  final landed = ValueNotifier(false);

  final page = GlobalKey();
  final listTop = GlobalKey();
  final strip = GlobalKey();

  List<Payslip> _slips = const [];
  Set<String> _new = const {};
  _Course? _course;

  bool get hasRun => _slips.isNotEmpty;
  bool get isRunning => hasRun && !landed.value;
  int get count => _slips.length;

  /// Whether someone was paid by this run.
  bool isNew(String staffId) => _new.contains(staffId);

  /// What the first [n] people were paid.
  int paidTo(int n) => _slips.take(n).fold(0, (sum, s) => sum + s.net);

  static const _appear = 200;
  static const _drop = 320;

  /// Quicker for a few people, and never longer than this for many.
  int get _travel => math.min(1300, 260 + count * 60);

  void begin(List<Payslip> slips, {required bool calm}) {
    _slips = slips;
    _new = {for (final s in slips) s.staffId};
    passed.value = calm ? count : 0;
    landed.value = calm;
  }

  void clear() {
    clock.stop();
    _course = null;
    _slips = const [];
    _new = const {};
    passed.value = 0;
    landed.value = false;
  }

  /// Sends the envelope off, down rows that are [row] points high.
  void start(BuildContext context, {required double row}) {
    final list = listTop.currentContext?.findRenderObject();
    final slot = rectOf(strip);
    final frame = page.currentContext?.findRenderObject();
    if (list == null || slot == null || frame is! RenderBox) {
      passed.value = count;
      landed.value = true;
      return;
    }
    final top = MediaQuery.paddingOf(context).top + 56;
    final home = slot.shift(-frame.localToGlobal(Offset.zero));
    _course = _Course(
      from: scroll.offset,
      furthest: scroll.position.maxScrollExtent,
      list: RenderAbstractViewport.of(list).getOffsetToReveal(list, 0).offset,
      top: top,
      middle: top + (home.top - 12 - top) * .46,
      row: row,
      count: count,
      x: MediaQuery.widthOf(context) - PageFrame.margin(context) - 13,
      home: home.center,
    );
    clock
      ..duration = Duration(milliseconds: _appear + _travel + _drop)
      ..forward(from: 0);
  }

  double _part(int from, int length) {
    final at = clock.value * (_appear + _travel + _drop);
    return ((at - from) / length).clamp(0.0, 1.0);
  }

  double get appearing => _part(0, _appear);
  double get dropping => _part(_appear + _travel, _drop);

  /// Which row the envelope is over, counting from 0. It gathers speed.
  double get _row =>
      (count - 1) * math.pow(_part(_appear, _travel), 1.75).toDouble();

  void _follow() {
    final course = _course;
    if (course == null) return;
    scroll.jumpTo(course.scrollAt(_row, Motion.move.transform(appearing)));
    final done = dropping > 0
        ? count
        : appearing < 1
        ? 0
        : (_row + .6).floor().clamp(0, count);
    if (done > passed.value) {
      final context = page.currentContext;
      // One tick a row, or fewer when there are too many to tell apart.
      if (context != null && (count < 30 || done.isEven)) Haptic.tick(context);
      passed.value = done;
    }
    if (clock.isCompleted) landed.value = true;
  }

  /// The middle of the envelope on the page, or null when it is not there.
  Offset? get at {
    final course = _course;
    if (course == null || !clock.isAnimating) return null;
    final over = Offset(course.x, course.yOf(_row, scroll.offset));
    final t = dropping;
    if (t == 0) return over;
    final eased = Motion.move.transform(t);
    return Offset.lerp(over, course.home, eased)! -
        Offset(0, math.sin(t * math.pi) * 26);
  }

  void dispose() {
    clock.dispose();
    scroll.dispose();
    passed.dispose();
    landed.dispose();
  }
}

/// Where the envelope and the page go during one run.
class _Course {
  const _Course({
    required this.from,
    required this.furthest,
    required this.list,
    required this.top,
    required this.middle,
    required this.row,
    required this.count,
    required this.x,
    required this.home,
  });

  /// Where the page was scrolled to, and how far it can go.
  final double from;
  final double furthest;

  /// How far to scroll for the list to start right under the title bar.
  final double list;
  final double top;

  /// Where on the page the envelope is kept while the list moves past it.
  final double middle;
  final double row;
  final int count;
  final double x;
  final Offset home;

  double _middleOf(double index) => (index + .5) * row;

  double scrollAt(double index, double joined) {
    final wanted = (list + _middleOf(index) - (middle - top)).clamp(
      0.0,
      furthest,
    );
    return from + (wanted - from) * joined;
  }

  double yOf(double index, double scrolled) =>
      top + list - scrolled + _middleOf(index);
}

/// The envelope on its way down, with the total so far beside it.
class PayRunner extends StatelessWidget {
  const PayRunner(this.run, {super.key});

  final PayRun run;

  static const _width = 58.0;

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: Material(
      type: MaterialType.transparency,
      child: AnimatedBuilder(
        animation: run.clock,
        child: const Envelope(width: _width),
        builder: (context, envelope) {
          final at = run.at;
          if (at == null) return const SizedBox.shrink();
          final shown = Motion.pop.transform(run.appearing);
          final grown = Motion.move.transform(run.dropping);
          // Leans back a little as it gathers speed.
          final lean = -.1 * math.sin(run.clock.value * math.pi);
          return Stack(
            children: [
              Positioned(
                right: MediaQuery.widthOf(context) - at.dx - _width / 2,
                top: at.dy - 30,
                height: 60,
                child: Row(
                  spacing: 8,
                  children: [
                    Opacity(
                      opacity: (shown - run.dropping * 2.5).clamp(0, 1),
                      child: _Counted(run),
                    ),
                    Transform.scale(
                      scale:
                          shown *
                          (1 + (PayRunStrip.envelope / _width - 1) * grown),
                      child: Transform.rotate(angle: lean, child: envelope),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

/// The total handed out so far.
class _Counted extends StatelessWidget {
  const _Counted(this.run);

  final PayRun run;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.ink,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: ValueListenableBuilder(
          valueListenable: run.passed,
          builder: (context, passed, _) => Text(
            context.fmt.money(run.paidTo(passed)),
            textScaler: TextScaler.noScaling,
            style: context.type.number.copyWith(color: p.canvas, fontSize: 17),
          ),
        ),
      ),
    );
  }
}

/// Sits where the slider was: counts people while the envelope runs, then keeps
/// the envelope, stamped, and what was in it.
class PayRunStrip extends StatelessWidget {
  const PayRunStrip(this.run, {super.key, required this.month});

  final PayRun run;
  final DateTime month;

  /// How wide the envelope is once it is here.
  static const envelope = 98.0;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    return ListenableBuilder(
      listenable: Listenable.merge([run.passed, run.landed]),
      builder: (context, _) {
        final landed = run.landed.value;
        final passed = run.passed.value;
        final people = Fmt.count(run.count, 'person', 'people');
        return Semantics(
          liveRegion: landed,
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: Row(
              children: [
                SizedBox(
                  key: run.strip,
                  width: envelope,
                  height: envelope * .7,
                  child: landed
                      ? Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.center,
                          children: [
                            const Envelope(width: envelope),
                            Stamp(
                              'PAID',
                              detail: context.fmt.month(month).toUpperCase(),
                              color: p.onAccent,
                              size: 19,
                              angle: -.12,
                            ),
                          ],
                        )
                      : const EnvelopePlace(),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        landed ? '$people paid' : '$passed of $people paid',
                        style: type.row,
                      ),
                      Stack(
                        alignment: AlignmentDirectional.centerStart,
                        children: [
                          // The envelope brings the total with it. Until then
                          // only its room is kept.
                          AnimatedOpacity(
                            opacity: landed ? 1 : 0,
                            duration: context.motion(Motion.base),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                context.fmt.money(run.paidTo(run.count)),
                                style: type.figure.copyWith(fontSize: 28),
                              ),
                            ),
                          ),
                          if (!landed)
                            CustomPaint(
                              size: const Size(double.infinity, 8),
                              painter: _PeoplePainter(
                                passed: passed,
                                count: run.count,
                                color: p.accent,
                                empty: p.tint(p.accent, .2),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// One short dash for each person, filled once they are paid.
class _PeoplePainter extends CustomPainter {
  const _PeoplePainter({
    required this.passed,
    required this.count,
    required this.color,
    required this.empty,
  });

  final int passed;
  final int count;
  final Color color;
  final Color empty;

  @override
  void paint(Canvas canvas, Size size) {
    final step = size.width / count;
    // Too many to tell apart become one line.
    final gap = step < 6 ? 0.0 : 3.0;
    for (var i = 0; i < count; i++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(i * step, 0, step - gap, size.height),
          Radius.circular(gap),
        ),
        Paint()..color = i < passed ? color : empty,
      );
    }
  }

  @override
  bool shouldRepaint(_PeoplePainter old) =>
      old.passed != passed ||
      old.count != count ||
      old.color != color ||
      old.empty != empty;
}
