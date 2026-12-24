import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'dish_art.dart';

/// The lunch tray. Dishes stand on it side by side and move over when another
/// one joins them; it dips each time one lands.
class Tray extends StatefulWidget {
  const Tray({
    super.key,
    required this.dishes,
    required this.placeOf,
    this.inTheAir = const {},
    this.lands = 0,
    this.onTake,
    this.hint,
  });

  final List<Dish> dishes;

  /// The key of a dish's place on the tray, so a flying dish can find it.
  final GlobalKey Function(Dish dish) placeOf;

  /// Dishes on their way here: their place is kept, but they are not in it yet.
  final Set<String> inTheAir;

  /// How many dishes have landed so far.
  final int lands;

  /// Called when a dish on the tray is tapped. Null when nothing can change.
  final ValueChanged<Dish>? onTake;

  /// Shown while the tray is empty.
  final String? hint;

  @override
  State<Tray> createState() => _TrayState();
}

class _TrayState extends State<Tray> with SingleTickerProviderStateMixin {
  static const _dish = 66.0;
  static const _height = _dish * .8 + 13;

  late final _bump = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
    value: 1,
  );

  @override
  void didUpdateWidget(Tray old) {
    super.didUpdateWidget(old);
    if (old.lands != widget.lands && !context.calm) _bump.forward(from: 0);
  }

  @override
  void dispose() {
    _bump.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final green = p.isDark ? const Color(0xFF2E8B68) : const Color(0xFF3FA37C);
    final n = widget.dishes.length;
    return AnimatedBuilder(
      animation: _bump,
      child: LayoutBuilder(
        builder: (context, box) {
          final place = math.min(
            _dish + 4,
            (box.maxWidth - 24) / math.max(n, 1),
          );
          final start = (box.maxWidth - place * n) / 2;
          return SizedBox(
            height: _height,
            child: CustomPaint(
              painter: _TrayPainter(green, front: false),
              foregroundPainter: _TrayPainter(green, front: true),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (widget.hint case final hint? when n == 0)
                    Positioned.fill(
                      bottom: 16,
                      child: Center(
                        child: Text(
                          hint,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          textScaler: MediaQuery.textScalerOf(context)
                              .clamp(maxScaleFactor: 1.2),
                          style: context.type.small,
                        ),
                      ),
                    ),
                  for (final (i, d) in widget.dishes.indexed)
                    AnimatedPositioned(
                      key: ValueKey(d.id),
                      duration: context.motion(Motion.base),
                      curve: Motion.enter,
                      left: start + place * i + 2,
                      bottom: 8,
                      width: place - 4,
                      child: _onTray(context, d, place - 4),
                    ),
                ],
              ),
            ),
          );
        },
      ),
      builder: (context, child) => Transform.translate(
        offset: Offset(0, 5 * _wobble(_bump.value)),
        child: child,
      ),
    );
  }

  Widget _onTray(BuildContext context, Dish dish, double width) {
    final landed = !widget.inTheAir.contains(dish.id);
    final last = dish.id == widget.dishes.last.id;
    final art = SizedBox(
      key: widget.placeOf(dish),
      width: width,
      height: width * .8,
      child: landed
          ? AnimatedBuilder(
              animation: _bump,
              child: DishArt(dish, width: width),
              builder: (context, child) {
                // Lands with a squash, and stretches back up.
                final s = last ? _wobble(_bump.value) : 0.0;
                return Transform.scale(
                  alignment: Alignment.bottomCenter,
                  scaleX: 1 + .13 * s,
                  scaleY: 1 - .2 * s,
                  child: child,
                );
              },
            )
          : null,
    );
    final take = widget.onTake;
    return take == null
        ? Semantics(label: dish.name, child: art)
        : Pressable(
            onTap: () => take(dish),
            label: 'Take ${dish.name} off the tray',
            dip: .9,
            child: art,
          );
  }

  /// Down, then a little up, then still.
  static double _wobble(double t) =>
      math.sin(t * math.pi * 3) * math.pow(1 - t, 2);
}

/// A green tray from the side. The front edge is drawn over the dishes, so they
/// stand in it rather than on top.
class _TrayPainter extends CustomPainter {
  const _TrayPainter(this.color, {required this.front});

  final Color color;
  final bool front;

  @override
  void paint(Canvas canvas, Size size) {
    final Size(width: w, height: h) = size;
    if (!front) {
      canvas.drawPath(
        Path()
          ..moveTo(16, h - 19)
          ..lineTo(w - 16, h - 19)
          ..lineTo(w - 4, h - 7)
          ..lineTo(4, h - 7)
          ..close(),
        Paint()..color = Color.lerp(color, Colors.black, .3)!,
      );
      return;
    }
    canvas
      ..drawPath(
        Path()
          ..moveTo(0, h - 12)
          ..lineTo(w, h - 12)
          ..quadraticBezierTo(w - 3, h, w - 16, h)
          ..lineTo(16, h)
          ..quadraticBezierTo(3, h, 0, h - 12),
        Paint()..color = color,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(-1, h - 13, w + 2, 4.5),
          const Radius.circular(2.25),
        ),
        Paint()..color = Color.lerp(color, Colors.white, .32)!,
      );
  }

  @override
  bool shouldRepaint(_TrayPainter old) => old.color != color;
}

/// One dish in the air between the menu and the tray. Place it in a [Stack] that
/// fills the screen.
class DishHop extends StatefulWidget {
  const DishHop(
    this.dish, {
    super.key,
    required this.from,
    required this.to,
    required this.onLand,
  });

  final Dish dish;
  final Rect from;

  /// Asked again on every frame, because places on the tray move over while a
  /// dish is in the air.
  final Rect? Function() to;
  final VoidCallback onLand;

  @override
  State<DishHop> createState() => _DishHopState();
}

class _DishHopState extends State<DishHop> with SingleTickerProviderStateMixin {
  late final _controller =
      AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 540),
        )
        ..addStatusListener((s) {
          if (s.isCompleted) widget.onLand();
        })
        ..forward();
  late Rect _to = widget.to() ?? widget.from;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    child: DishArt(widget.dish, width: widget.from.width),
    builder: (context, child) {
      _to = widget.to() ?? _to;
      final t = _controller.value;
      final path = _to.center - widget.from.center;
      // Thrown, not slid: sideways at an even pace, up and then down.
      final lift = 46 + path.distance * .16;
      final at =
          widget.from.center +
          Offset(path.dx * t, path.dy * t - 4 * lift * t * (1 - t));
      final size = lerpDouble(widget.from.width, _to.width, t);
      return Positioned(
        left: at.dx - widget.from.width / 2,
        top: at.dy - widget.from.height / 2,
        child: IgnorePointer(
          child: Transform.rotate(
            angle: math.sin(t * math.pi) * (path.dx < 0 ? -.16 : .16),
            child: Transform.scale(
              scale: size / widget.from.width,
              child: child,
            ),
          ),
        ),
      );
    },
  );

  static double lerpDouble(double a, double b, double t) => a + (b - a) * t;
}
