import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import 'awake.dart';
import 'motion.dart';

/// Rolls a number up or down to its new value.
class CountUp extends StatelessWidget {
  const CountUp(
    this.value, {
    super.key,
    required this.style,
    this.format = _plain,
    this.from = 0,
    this.duration = Motion.scene,
  });

  final num value;
  final TextStyle style;
  final String Function(num value) format;
  final num from;
  final Duration duration;

  static String _plain(num v) => v.round().toString();

  @override
  Widget build(BuildContext context) => Semantics(
    label: format(value),
    excludeSemantics: true,
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: from.toDouble(), end: value.toDouble()),
      duration: context.motion(duration),
      curve: Motion.enter,
      builder: (context, v, _) =>
          Text(format(v), style: style, maxLines: 1, softWrap: false),
    ),
  );
}

/// Digits that roll like an old odometer when the number changes.
class Odometer extends StatelessWidget {
  const Odometer(this.text, {super.key, required this.style});

  /// The formatted number, e.g. `4,120`.
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final characters = text.split('');
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, c) in characters.indexed)
            // Keyed from the right, so the units stay the units when the number
            // gains a digit.
            KeyedSubtree(
              key: ValueKey(characters.length - i),
              child: int.tryParse(c) == null
                  ? Text(c, style: style)
                  : _Digit(int.parse(c), style),
            ),
        ],
      ),
    );
  }
}

class _Digit extends StatefulWidget {
  const _Digit(this.digit, this.style);

  final int digit;
  final TextStyle style;

  @override
  State<_Digit> createState() => _DigitState();
}

class _DigitState extends State<_Digit> {
  /// Where the drum stands. It turns on past 9, so its last digit is the one
  /// that shows.
  late int _drum = widget.digit;

  @override
  void didUpdateWidget(_Digit old) {
    super.didUpdateWidget(old);
    // The nearer way round: 9 to 0 is one step on, not nine back.
    _drum += (widget.digit - _drum + 4) % 10 - 4;
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: _drum.toDouble()),
    duration: context.motion(Motion.scene),
    curve: Motion.enter,
    builder: (context, v, _) {
      final low = v.floor();
      final part = v - low;
      Widget face(int n, double dy) => FractionalTranslation(
        translation: Offset(0, dy),
        child: Text('${n % 10}', style: widget.style),
      );
      return ClipRect(
        child: Stack(children: [face(low, -part), face(low + 1, 1 - part)]),
      );
    },
  );
}

/// A two-sided card that turns over in 3D.
class Flip extends StatelessWidget {
  const Flip({
    super.key,
    required this.flipped,
    required this.front,
    required this.back,
    this.axis = Axis.horizontal,
    this.duration = const Duration(milliseconds: 620),
  });

  final bool flipped;
  final Widget front;
  final Widget back;

  /// The direction it turns: horizontal like a page, vertical like a flap.
  final Axis axis;
  final Duration duration;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: flipped ? 1 : 0),
    duration: context.motion(duration),
    curve: Motion.move,
    builder: (context, t, _) {
      final showBack = t > .5;
      final angle = (showBack ? t - 1 : t) * math.pi;
      final across = axis == Axis.horizontal;
      return Turn(
        x: across ? 0 : angle,
        y: across ? angle : 0,
        child: showBack ? back : front,
      );
    },
  );
}

/// Turns something flat about its middle in 3D, by [x] radians like a flap and
/// [y] radians like a page.
///
/// Its nearest corner stays level with the page and the rest falls away behind,
/// so it never grows out of the space it has.
class Turn extends SingleChildRenderObjectWidget {
  const Turn({super.key, this.x = 0, this.y = 0, super.child});

  final double x;
  final double y;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTurn(x, y);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderTurn).turn(x, y);
}

class _RenderTurn extends RenderTransform {
  _RenderTurn(this._x, this._y)
    : super(transform: Matrix4.identity(), alignment: Alignment.center);

  double _x;
  double _y;

  void turn(double x, double y) {
    if (x == _x && y == _y) return;
    _x = x;
    _y = y;
    if (hasSize) _place();
  }

  /// How far back it has to stand depends on how big it is.
  @override
  void performLayout() {
    super.performLayout();
    _place();
  }

  void _place() {
    final nearest =
        size.height / 2 * math.sin(_x).abs() +
        size.width / 2 * (math.sin(_y) * math.cos(_x)).abs();
    transform = Matrix4.identity()
      ..setEntry(3, 2, .0012)
      ..translateByDouble(0, 0, nearest, 1)
      ..rotateX(_x)
      ..rotateY(_y);
  }
}

/// Shakes sideways each time [trigger] changes. Used when something is refused.
class Shake extends StatefulWidget {
  const Shake({super.key, required this.trigger, required this.child});

  final int trigger;
  final Widget child;

  @override
  State<Shake> createState() => _ShakeState();
}

class _ShakeState extends State<Shake> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 440),
  );

  @override
  void didUpdateWidget(Shake old) {
    super.didUpdateWidget(old);
    if (old.trigger != widget.trigger && !context.calm) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    child: widget.child,
    builder: (context, child) {
      final t = _controller.value;
      final dx = math.sin(t * math.pi * 5) * 9 * (1 - t);
      return Transform.translate(offset: Offset(dx, 0), child: child);
    },
  );
}

/// Hangs from its top edge and settles after a push, like a pinned note.
/// It swings once when it appears and again whenever [nudge] changes.
class Swing extends StatefulWidget {
  const Swing({
    super.key,
    this.angle = .035,
    this.nudge = 0,
    this.alignment = Alignment.topCenter,
    required this.child,
  });

  /// How far it swings, in radians. Negative starts the other way.
  final double angle;
  final int nudge;
  final Alignment alignment;
  final Widget child;

  @override
  State<Swing> createState() => _SwingState();
}

class _SwingState extends State<Swing> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
    value: 1,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!context.calm) _controller.forward(from: 0);
  }

  @override
  void didUpdateWidget(Swing old) {
    super.didUpdateWidget(old);
    if (old.nudge != widget.nudge && !context.calm) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    child: widget.child,
    builder: (context, child) {
      final t = _controller.value;
      final swing = math.cos(t * math.pi * 5) * math.exp(-t * 4.2) * (1 - t);
      return Transform.rotate(
        angle: widget.angle * swing,
        alignment: widget.alignment,
        child: child,
      );
    },
  );
}

/// A tick that draws itself. Set [done] to run it.
class DrawnTick extends StatelessWidget {
  const DrawnTick({
    super.key,
    this.done = true,
    this.size = 24,
    this.color,
    this.width = 3,
  });

  final bool done;
  final double size;
  final Color? color;
  final double width;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: done ? 1 : 0),
    duration: context.motion(Motion.slow),
    curve: Motion.enter,
    builder: (context, t, _) => CustomPaint(
      size: Size.square(size),
      painter: _TickPainter(t, color ?? context.colors.accent, width),
    ),
  );
}

class _TickPainter extends CustomPainter {
  const _TickPainter(this.t, this.color, this.width);

  final double t;
  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    if (t == 0) return;
    final s = size.shortestSide;
    final path = Path()
      ..moveTo(s * .2, s * .53)
      ..lineTo(s * .42, s * .74)
      ..lineTo(s * .81, s * .28);
    final metric = path.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * t),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_TickPainter old) =>
      old.t != t || old.color != color || old.width != width;
}

/// Confetti that bursts whenever [burst] changes to a new non-zero value.
/// Place it over the content with `Positioned.fill`.
class Confetti extends StatefulWidget {
  const Confetti({
    super.key,
    required this.burst,
    this.origin = const Alignment(0, -.2),
  });

  final int burst;
  final Alignment origin;

  @override
  State<Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<Confetti>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.burst != 0) _fire();
  }

  @override
  void didUpdateWidget(Confetti old) {
    super.didUpdateWidget(old);
    if (widget.burst != old.burst && widget.burst != 0) _fire();
  }

  void _fire() {
    if (!context.calm) _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          size: Size.infinite,
          painter: _controller.isAnimating
              ? _ConfettiPainter(_controller.value, widget.burst, [
                  p.sun,
                  p.accent,
                  ...p.series.take(4),
                ], widget.origin)
              : null,
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter(this.t, this.seed, this.colors, this.origin);

  final double t;
  final int seed;
  final List<Color> colors;
  final Alignment origin;

  static const _count = 90;

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(seed * 7919);
    final start = origin.alongSize(size);
    final seconds = t * 2.4;
    final paint = Paint();
    for (var i = 0; i < _count; i++) {
      final angle = -math.pi / 2 + (r.nextDouble() - .5) * 2.4;
      final speed = 260 + r.nextDouble() * 520;
      final drag = 1.6 + r.nextDouble();
      final travel = (1 - math.exp(-drag * seconds)) / drag;
      final sway = math.sin(seconds * (3 + r.nextDouble() * 4) + i) * 10;
      final position = start.translate(
        math.cos(angle) * speed * travel + sway * seconds,
        math.sin(angle) * speed * travel + 210 * seconds * seconds,
      );
      final spin = seconds * (4 + r.nextDouble() * 9) + i;
      final w = 6 + r.nextDouble() * 6;
      final round = r.nextInt(4) == 0;
      paint.color = colors[i % colors.length].withValues(
        alpha: (1 - ((t - .7) / .3).clamp(0.0, 1.0)),
      );
      canvas
        ..save()
        ..translate(position.dx, position.dy)
        ..rotate(spin * .6);
      // Turning edge-on as it tumbles.
      final flat = math.cos(spin).abs().clamp(.15, 1.0);
      if (round) {
        canvas.scale(1, flat);
        canvas.drawCircle(Offset.zero, w * .5, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: w,
              height: w * .62 * flat,
            ),
            const Radius.circular(1.5),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t || old.seed != seed;
}

/// Runs from 0 to 1 over and over while the phone is in use, and holds still
/// when motion is off.
class Loop extends StatefulWidget {
  const Loop({
    super.key,
    required this.period,
    required Widget Function(BuildContext context, double t, Widget? child)
    this.builder,
    this.child,
    this.rest = 0,
  }) : painter = null,
       size = Size.zero;

  /// For something drawn. It only repaints, so nothing around it is laid out
  /// again on every frame. Hand the animation to [CustomPainter.repaint].
  const Loop.paint({
    super.key,
    required this.period,
    required CustomPainter Function(Animation<double> t) this.painter,
    required this.size,
    this.rest = 0,
  }) : builder = null,
       child = null;

  final Duration period;
  final Widget Function(BuildContext context, double t, Widget? child)? builder;
  final Widget? child;
  final CustomPainter Function(Animation<double> t)? painter;
  final Size size;

  /// The value to hold when motion is off.
  final double rest;

  @override
  State<Loop> createState() => _LoopState();
}

class _LoopState extends State<Loop> with SingleTickerProviderStateMixin {
  bool _resting = false;
  late final _controller = AnimationController(
    vsync: this,
    duration: widget.period,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.calm) {
      _controller
        ..stop()
        ..value = widget.rest;
    } else if (Awake.of(context)) {
      if (!_controller.isAnimating || _resting) _controller.repeat();
      _resting = false;
    } else {
      // Finish the beat instead of freezing halfway through it.
      _controller.forward();
      _resting = true;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.painter case final painter?) {
      return RepaintBoundary(
        child: CustomPaint(size: widget.size, painter: painter(_controller)),
      );
    }
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) =>
          widget.builder!(context, _controller.value, child),
    );
  }
}

/// The small beating dot that marks something as live.
class LiveDot extends StatelessWidget {
  const LiveDot({super.key, this.size = 9, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? context.colors.sun;
    return ExcludeSemantics(
      child: Loop.paint(
        period: const Duration(milliseconds: 1800),
        rest: 1,
        size: Size.square(size),
        painter: (t) => _LivePainter(t, color),
      ),
    );
  }
}

class _LivePainter extends CustomPainter {
  const _LivePainter(this.t, this.color) : super(repaint: t);

  final Animation<double> t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final eased = Curves.easeOut.transform(t.value);
    canvas
      ..drawCircle(
        center,
        r * (1 + eased * 1.3),
        Paint()..color = color.withValues(alpha: (1 - eased) * .55),
      )
      ..drawCircle(center, r, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_LivePainter old) => old.t != t || old.color != color;
}
