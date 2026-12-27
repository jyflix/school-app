import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/clock.dart';
import '../motion/awake.dart';
import '../motion/effects.dart';
import '../motion/motion.dart';
import '../motion/pressable.dart';
import '../motion/reveal.dart';
import '../theme/theme.dart';
import '../utils/format.dart';
import '../widgets/fit_text.dart';
import '../widgets/page_frame.dart';
import '../widgets/roomy.dart';
import 'sky_colors.dart';
import 'sky_painter.dart';

/// Where the school day sits on the clock, in minutes after midnight.
@immutable
class DayDial {
  const DayDial({
    required this.start,
    required this.end,
    this.stops = const [],
  });

  final int start;
  final int end;

  /// Stretches drawn along the arc, such as lessons and breaks.
  final List<({int start, int end})> stops;

  /// Position of a minute on the dial. Before the first bell it falls to -.25,
  /// after the last it climbs to 1.25, three hours either side.
  double positionOf(num minute) {
    if (minute < start) {
      return -math.min(1, (start - minute) / 180) * .25;
    }
    if (minute > end) {
      return 1 + math.min(1, (minute - end) / 180) * .25;
    }
    return (minute - start) / (end - start);
  }

  int minuteAt(double t) => (start + t.clamp(0, 1) * (end - start)).round();

  List<DialSpan> get spans => [
    for (final s in stops) (from: positionOf(s.start), to: positionOf(s.end)),
  ];
}

/// What is happening at one minute of the day.
@immutable
class DayMoment {
  const DayMoment({
    required this.title,
    this.eyebrow = 'Now',
    this.detail = '',
    this.badge,
    this.live = true,
  });

  /// A word or two above the title: "Now", "Next", "Break".
  final String eyebrow;
  final String title;
  final String detail;

  /// Short text in a pill, such as the time left.
  final String? badge;

  /// Shows the beating sun dot.
  final bool live;
}

/// The top of every Today page: the school day as a sky.
///
/// The sun sits where the day is. Dragging it scrubs through the day, and
/// [momentAt] says what to show for the minute under it. Letting go sends it
/// back to now. Scrolling raises the hill until it becomes the app bar.
class SkyHero extends StatelessWidget {
  const SkyHero({
    super.key,
    required this.greeting,
    required this.dial,
    required this.momentAt,
    this.actions = const [],
    this.onTapMoment,
    this.scrubbing,
    this.hint,
    this.onHintUsed,
  });

  final String greeting;
  final DayDial dial;
  final DayMoment Function(int minute) momentAt;

  /// Buttons in the top corner. They are given the colour to draw in.
  final List<Widget Function(Color color)> actions;

  /// Called with the minute being shown.
  final void Function(int minute)? onTapMoment;

  /// Set to the minute under the sun while it is being dragged, else null.
  final ValueNotifier<int?>? scrubbing;

  /// Shown beside the sun, which nudges sideways, until someone drags it.
  final String? hint;
  final VoidCallback? onHintUsed;

  @override
  Widget build(BuildContext context) {
    // Bigger text needs a taller hill. Past 1.4 the hero stops growing.
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final text = scale.clamp(1.0, 1.4);
    final short = (MediaQuery.heightOf(context) * .5).clamp(300.0, 352.0);
    return TextSize(
      TextScaler.linear(text),
      child: SliverPersistentHeader(
        pinned: true,
        delegate: _HeroDelegate(
          hero: this,
          inset: MediaQuery.paddingOf(context).top,
          tall: short + (text - 1) * 150,
          compact: 58 + (text - 1) * 38,
          hillShare: 112 * text,
        ),
      ),
    );
  }
}

class _HeroDelegate extends SliverPersistentHeaderDelegate {
  const _HeroDelegate({
    required this.hero,
    required this.inset,
    required this.tall,
    required this.compact,
    required this.hillShare,
  });

  final SkyHero hero;
  final double inset;
  final double tall;
  final double compact;
  final double hillShare;

  @override
  double get maxExtent => inset + tall;

  @override
  double get minExtent => inset + compact;

  @override
  OverScrollHeaderStretchConfiguration get stretchConfiguration =>
      OverScrollHeaderStretchConfiguration();

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      _HeroBody(
        hero: hero,
        inset: inset,
        hillShare: hillShare,
        compact: compact,
        shrink: (shrinkOffset / (maxExtent - minExtent)).clamp(0.0, 1.0),
        fullHeight: maxExtent,
      );

  @override
  bool shouldRebuild(_HeroDelegate old) => true;
}

class _HeroBody extends StatefulWidget {
  const _HeroBody({
    required this.hero,
    required this.inset,
    required this.hillShare,
    required this.compact,
    required this.shrink,
    required this.fullHeight,
  });

  final SkyHero hero;
  final double inset;
  final double hillShare;
  final double compact;
  final double shrink;
  final double fullHeight;

  @override
  State<_HeroBody> createState() => _HeroBodyState();
}

class _HeroBodyState extends State<_HeroBody> with TickerProviderStateMixin {
  /// The sun's position. Unbounded, because night lies outside 0 to 1.
  late final _sun = AnimationController.unbounded(vsync: this);
  late final _drift = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 90),
  );

  /// Two small tugs that show the sun can be moved.
  late final _nudge = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  );

  bool _rose = false;
  bool _dragging = false;
  int? _lastStop;

  DayDial get _dial => widget.hero.dial;

  /// Where the sky below the greeting begins to listen for the sun.
  double get _dragTop => widget.inset + 60;

  /// How far from its middle a finger still takes hold of the sun.
  static const _reach = 44.0;

  double get _now {
    final now = context.read<SchoolClock>().now;
    return _dial.positionOf(now.hour * 60 + now.minute + now.second / 60);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final calm = context.calm;
    if (!_rose) {
      _rose = true;
      if (calm) {
        _sun.value = _now;
      } else {
        // The day begins again each time the page is opened.
        _sun.value = -.1;
        _sun.animateTo(
          _now,
          duration: const Duration(milliseconds: 1500),
          curve: Motion.enter,
        );
      }
    }
    if (calm || !Awake.of(context)) {
      _drift.stop();
      _nudge.stop();
    } else {
      if (!_drift.isAnimating) _drift.repeat();
      if (widget.hero.hint != null && !_nudge.isAnimating) _nudge.repeat();
    }
  }

  void _grab() {
    _sun.stop();
    _nudge.stop();
    if (widget.hero.hint != null) widget.hero.onHintUsed?.call();
    setState(() => _dragging = true);
  }

  @override
  void dispose() {
    _sun.dispose();
    _drift.dispose();
    _nudge.dispose();
    super.dispose();
  }

  void _dragTo(double x, SunArc arc) {
    final t = arc.positionFor(x);
    final minute = _dial.minuteAt(t);
    final stop = _dial.stops.indexWhere(
      (s) => minute >= s.start && minute < s.end,
    );
    if (stop != _lastStop) {
      _lastStop = stop;
      Haptic.tick(context);
    }
    _sun.value = t;
    widget.hero.scrubbing?.value = minute;
  }

  void _step(int direction) {
    // Screen readers move the sun one stop at a time.
    int stopAt(int minute) =>
        _dial.stops.indexWhere((s) => minute >= s.start && minute < s.end);
    final next = (stopAt(_dial.minuteAt(_sun.value)) + direction).clamp(
      0,
      _dial.stops.length - 1,
    );
    if (next == stopAt(context.read<SchoolClock>().minuteOfDay)) {
      return _release();
    }
    setState(() => _dragging = true);
    _sun.value = _dial.positionOf(_dial.stops[next].start + 1);
    widget.hero.scrubbing?.value = _dial.stops[next].start + 1;
  }

  void _release([double velocity = 0]) {
    setState(() {
      _dragging = false;
      _lastStop = null;
    });
    widget.hero.scrubbing?.value = null;
    if (context.calm) {
      _sun.value = _now;
      return;
    }
    _sun.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 90, damping: 13),
        _sun.value,
        _now,
        velocity,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final clock = context.watch<SchoolClock>();
    if (!_dragging && !_sun.isAnimating && _rose) {
      final target = _dial.positionOf(
        clock.minuteOfDay + clock.now.second / 60,
      );
      if ((_sun.value - target).abs() > .00005) _sun.value = target;
    }
    final p = context.colors;
    final type = context.type;
    final side = PageFrame.margin(context);
    final s = widget.shrink;

    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        final height = box.maxHeight;
        // Pulling the page down stretches the sky, not the hill.
        final stretch = math.max(0.0, height - widget.fullHeight);
        final horizon = widget.fullHeight - widget.hillShare + stretch;
        final arc = SunArc(
          width: width,
          top: widget.inset + 98 + stretch * .3,
          horizon: horizon,
          inset: math.max(38, width * .5 - 330),
        );
        final rise = Curves.easeInOut.transform(s);
        final hillTop = horizon - 4 + (-60 - horizon) * rise;
        final open = (1 - s * 2.4).clamp(0.0, 1.0);
        final block = (1 - (s - .46) / .24).clamp(0.0, 1.0);
        final closed = ((s - .72) / .28).clamp(0.0, 1.0);

        return AnimatedBuilder(
          animation: Listenable.merge([_sun, _nudge]),
          builder: (context, _) {
            final hinting =
                widget.hero.hint != null && !_dragging && !_sun.isAnimating;
            // Two quick tugs at the start of each loop, then rest.
            final n = (_nudge.value / .3).clamp(0.0, 1.0);
            final tug = hinting
                ? math.sin(n * math.pi * 4) * .016 * (1 - n)
                : 0;
            final t = _sun.value + tug;
            final sky = SkyColors.at(t, dark: p.isDark);
            final top = s > .4 ? Colors.white : sky.ink;
            final minute = _dragging ? _dial.minuteAt(t) : clock.minuteOfDay;
            final moment = widget.hero.momentAt(minute);
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: overlayFor(s > .4 ? Brightness.dark : sky.brightness)
                  .copyWith(
                    systemNavigationBarIconBrightness: p.isDark
                        ? Brightness.light
                        : Brightness.dark,
                  ),
              // One group to a screen reader, which begins with the greeting.
              // Flutter goes by where things are, and among the whole page
              // it took the sky for the end of it.
              child: Semantics(
                container: true,
                explicitChildNodes: true,
                child: Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    Positioned.fill(
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: SkyPainter(
                            t: t,
                            arc: arc,
                            hill: p.hill,
                            hillShade: p.hillShade,
                            dark: p.isDark,
                            hillTop: hillTop,
                            air: _drift,
                            sunRadius: _dragging ? 29 : 25,
                            dial: _dial.spans,
                            dialOpacity: open,
                          ),
                        ),
                      ),
                    ),
                    if (open > 0) ...[
                      Positioned(
                        left: 0,
                        right: 0,
                        top: _dragTop,
                        height: math.max(0, horizon - _dragTop),
                        child: _dragArea(arc, minute, moment),
                      ),
                      if (_dragging)
                        _bubble(
                          arc.at(t).translate(0, -56),
                          context.fmt.minute(minute),
                          width,
                          sky,
                        )
                      else if (hinting)
                        Positioned.fill(
                          child: Reveal(
                            child: Stack(
                              children: [
                                _bubble(
                                  arc.at(t).translate(0, 52),
                                  widget.hero.hint!,
                                  width,
                                  sky,
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                    Positioned(
                      left: side,
                      right: side - 8,
                      top: widget.inset + 6,
                      height: widget.compact - 12,
                      child: Row(
                        children: [
                          Expanded(
                            child: Stack(
                              alignment: AlignmentDirectional.centerStart,
                              children: [
                                if (open > 0)
                                  // The time rides above the sun while it is
                                  // dragged, so the greeting makes way.
                                  AnimatedOpacity(
                                    duration: Motion.quick,
                                    opacity: _dragging ? 0 : open,
                                    child: _greeting(type, top, minute),
                                  ),
                                if (closed > 0)
                                  Opacity(
                                    opacity: closed,
                                    child: _compactRow(type, moment),
                                  ),
                              ],
                            ),
                          ),
                          for (final action in widget.hero.actions) action(top),
                        ],
                      ),
                    ),
                    if (block > 0)
                      Positioned(
                        left: side,
                        right: side,
                        bottom: 18,
                        child: Opacity(
                          opacity: block,
                          child: _momentBlock(type, p, moment, minute, width),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _dragArea(SunArc arc, int minute, DayMoment moment) => Semantics(
    slider: true,
    label: 'Sundial. Swipe up or down to look through the day',
    value: '${context.fmt.minute(minute)}. ${moment.title}. ${moment.detail}',
    increasedValue: 'Later',
    decreasedValue: 'Earlier',
    onIncrease: () => _step(1),
    onDecrease: () => _step(-1),
    // Moving on to something else lets go of the sun.
    onDidLoseAccessibilityFocus: () {
      if (_dragging) _release();
    },
    child: RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: {
        _SunDrag: GestureRecognizerFactoryWithHandlers<_SunDrag>(
          _SunDrag.new,
          (drag) => drag
            ..onSun = ((at) =>
                (at - arc.at(_sun.value).translate(0, -_dragTop)).distance <=
                _reach)
            ..dragStartBehavior = DragStartBehavior.down
            ..onStart = (d) {
              _grab();
              _dragTo(d.localPosition.dx, arc);
            }
            ..onUpdate = ((d) => _dragTo(d.localPosition.dx, arc))
            ..onEnd = ((d) =>
                _release(d.velocity.pixelsPerSecond.dx / arc.width * .4))
            ..onCancel = () {
              if (_dragging) _release();
            },
        ),
      },
    ),
  );

  /// A label that travels with the sun, centred on [at].
  Widget _bubble(Offset at, String text, double width, SkyColors sky) {
    const w = 190.0;
    return Positioned(
      left: (at.dx - w / 2).clamp(8.0 - w / 5, width - w * .8 - 8),
      top: at.dy - 14,
      width: w,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: sky.ink,
                borderRadius: BorderRadius.circular(99),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 5,
                ),
                child: Text(
                  text,
                  maxLines: 1,
                  style: context.type.number.copyWith(
                    fontSize: 15,
                    color: sky.brightness == Brightness.dark
                        ? const Color(0xFF14171F)
                        : Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// It is also what a screen reader says when the page comes up, so that
  /// whoever has just switched hears who they are now.
  Widget _greeting(AppType type, Color color, int minute) => MergeSemantics(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          headingLevel: 1,
          namesRoute: true,
          child: FitText(
            widget.hero.greeting,
            style: type.title.copyWith(color: color, height: 1.1),
            smallest: .6,
          ),
        ),
        Text(
          context.fmt.weekday(context.read<SchoolClock>().now),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: type.small.copyWith(color: color, height: 1.25),
        ),
      ],
    ),
  );

  /// The lesson and how much of it is left. Without room for both, the name
  /// stays whole and the time goes.
  Widget _compactRow(AppType type, DayMoment moment) => LayoutBuilder(
    builder: (context, box) {
      final title = type.heading.copyWith(color: Colors.white);
      final small = type.small.copyWith(
        color: Colors.white.withValues(alpha: .86),
      );
      final badge = moment.badge;
      final roomy =
          badge != null &&
          (moment.live ? 19 : 0) +
                  lineWidth(context, moment.title, title) +
                  10 +
                  lineWidth(context, badge, small) <=
              box.maxWidth;
      return Row(
        children: [
          if (moment.live) ...[const LiveDot(), const SizedBox(width: 10)],
          Flexible(child: FitText(moment.title, style: title)),
          if (roomy) ...[
            const SizedBox(width: 10),
            Text(badge, maxLines: 1, style: small),
          ],
        ],
      );
    },
  );

  Widget _momentBlock(
    AppType type,
    Palette p,
    DayMoment m,
    int minute,
    double width,
  ) {
    final onTap = widget.hero.onTapMoment;
    final key = '${m.eyebrow}|${m.title}|${m.detail}';
    final badge = m.badge == null
        ? null
        : DecoratedBox(
            decoration: BoxDecoration(
              color: p.hillShade,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              child: Text(
                m.badge!,
                style: type.number.copyWith(
                  color: Colors.white,
                  fontSize: 14.5,
                ),
              ),
            ),
          );
    // Large text on a small phone leaves no room beside the title, so the
    // badge moves up a line.
    final tight = width / MediaQuery.textScalerOf(context).scale(1) < 300;
    final block = Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Swap(
            value: key,
            // Keeps up with the finger.
            duration: _dragging ? Motion.quick : Motion.base,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    if (m.live && !_dragging) ...[
                      const LiveDot(size: 8),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Text(
                        m.eyebrow,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: type.caption.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (tight && badge != null) ...[
                      const SizedBox(width: 12),
                      badge,
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                FitText(
                  m.title,
                  style: type.display.copyWith(
                    color: Colors.white,
                    fontSize: 28,
                  ),
                ),
                if (m.detail.isNotEmpty)
                  FitText(
                    m.detail,
                    style: type.small.copyWith(color: Colors.white),
                  ),
              ],
            ),
          ),
        ),
        if (!tight && badge != null) ...[const SizedBox(width: 12), badge],
      ],
    );
    if (onTap == null) return MergeSemantics(child: block);
    return Pressable(onTap: () => onTap(minute), child: block);
  }
}

/// Drags the sun sideways from anywhere in the sky. A finger that lands on the
/// sun has it at once: early and late its path is so steep that following it
/// would otherwise scroll the page.
class _SunDrag extends HorizontalDragGestureRecognizer {
  bool Function(Offset at) onSun = (_) => false;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    if (onSun(event.localPosition)) resolve(GestureDisposition.accepted);
  }
}
