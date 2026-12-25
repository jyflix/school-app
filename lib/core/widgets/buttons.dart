import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../motion/effects.dart';
import '../motion/motion.dart';
import '../motion/pressable.dart';
import '../theme/theme.dart';
import 'fit_text.dart';
import 'roomy.dart';

enum ButtonKind {
  /// The one thing to do on this screen.
  primary,

  /// Useful, but not the point of the screen.
  soft,

  /// Text only.
  plain,

  /// Deletes or cancels something.
  danger,
}

/// The app's button.
///
/// For work that takes a moment, give a [task] in place of [onPressed]. The
/// label turns into a small orbiting sun while it runs, then a tick if it
/// returned true.
class AppButton extends StatefulWidget implements Roomy {
  const AppButton(
    this.label, {
    super.key,
    this.onPressed,
    this.task,
    this.icon,
    this.kind = ButtonKind.primary,
    this.wide = false,
    this.small = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final Future<bool> Function()? task;
  final IconData? icon;
  final ButtonKind kind;

  /// Fills the width it is given.
  final bool wide;
  final bool small;

  @override
  State<AppButton> createState() => _AppButtonState();
}

enum _Phase { idle, busy, done }

class _AppButtonState extends State<AppButton>
    with SingleTickerProviderStateMixin {
  _Phase _phase = _Phase.idle;

  /// Holds the tick on screen for a moment. An animation rather than a timer,
  /// so it dies with the widget.
  late final _hold =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1100),
      )..addStatusListener((s) {
        if (s.isCompleted && mounted) setState(() => _phase = _Phase.idle);
      });

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  Future<void> _press() async {
    final task = widget.task;
    if (task == null) return widget.onPressed!();
    setState(() => _phase = _Phase.busy);
    var worked = false;
    try {
      worked = await task();
    } finally {
      if (mounted) {
        setState(() => _phase = worked ? _Phase.done : _Phase.idle);
        if (worked) {
          Haptic.success(context);
          unawaited(_hold.forward(from: 0));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final enabled = widget.onPressed != null || widget.task != null;
    final (background, foreground) = switch (widget.kind) {
      ButtonKind.primary => (p.accent, p.onAccent),
      ButtonKind.soft => (p.wash, p.isDark ? p.ink : p.accent),
      ButtonKind.plain => (Colors.transparent, p.accent),
      ButtonKind.danger => (p.tint(p.bad), p.badText),
    };
    final fill = enabled || widget.kind == ButtonKind.plain
        ? background
        : p.surface;
    final ink = enabled ? foreground : p.inkFaint;
    final height = widget.small ? 44.0 : 54.0;
    final style = context.type.label.copyWith(
      color: ink,
      fontSize: widget.small ? 15 : 16.5,
    );

    final label = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.icon != null) ...[
          Icon(widget.icon, size: widget.small ? 19 : 22, color: ink, fill: 1),
          SizedBox(width: widget.small ? 7 : 9),
        ],
        Flexible(
          child: WholeWords(
            widget.label,
            style: style,
            maxLines: 2,
            textAlign: TextAlign.center,
            textWidthBasis: TextWidthBasis.longestLine,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );

    return Pressable(
      onTap: enabled && _phase == _Phase.idle ? _press : null,
      label: switch (_phase) {
        _Phase.idle => null,
        _Phase.busy => '${widget.label}, working',
        _Phase.done => '${widget.label}, done',
      },
      radius: widget.small ? Corners.control : Corners.tile,
      child: AnimatedContainer(
        duration: context.motion(Motion.base),
        constraints: BoxConstraints(
          minHeight: height,
          minWidth: widget.wide ? double.infinity : 0,
        ),
        padding: EdgeInsets.symmetric(
          horizontal: widget.kind == ButtonKind.plain
              ? 10
              : widget.small
              ? 16
              : 22,
          vertical: 8,
        ),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(
            widget.small ? Corners.control : Corners.tile,
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedOpacity(
              opacity: _phase == _Phase.idle ? 1 : 0,
              duration: context.motion(Motion.quick),
              child: label,
            ),
            if (_phase == _Phase.busy)
              SunSpinner(color: ink, size: widget.small ? 20 : 24),
            if (_phase == _Phase.done)
              DrawnTick(color: ink, size: widget.small ? 22 : 28, width: 3.4),
          ],
        ),
      ),
    );
  }
}

/// A small sun going round its orbit. The app's loading indicator.
class SunSpinner extends StatelessWidget {
  const SunSpinner({super.key, this.size = 28, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? context.colors.accent;
    return Semantics(
      label: 'Loading',
      child: Loop(
        period: const Duration(milliseconds: 1100),
        builder: (context, t, _) => CustomPaint(
          size: Size.square(size),
          painter: _SpinnerPainter(t, color),
        ),
      ),
    );
  }
}

class _SpinnerPainter extends CustomPainter {
  const _SpinnerPainter(this.t, this.color);

  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final orbit = size.shortestSide * .36;
    final angle = t * math.pi * 2 - math.pi / 2;
    canvas
      ..drawCircle(
        center,
        orbit,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = size.shortestSide * .075
          ..color = color.withValues(alpha: .28),
      )
      ..drawCircle(
        center + Offset(math.cos(angle), math.sin(angle)) * orbit,
        size.shortestSide * .15,
        Paint()..color = color,
      );
  }

  @override
  bool shouldRepaint(_SpinnerPainter old) => old.t != t || old.color != color;
}

/// A round icon button, at least 44 points across. [label] is read aloud and
/// shown on long press.
class RoundButton extends StatelessWidget {
  const RoundButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
    this.background,
    this.badge = 0,
    this.size = 46,
    this.iconSize = 25,
    this.fill = 0,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;
  final Color? background;

  /// A count shown on the corner. Zero hides it.
  final int badge;
  final double size;
  final double iconSize;

  /// How filled-in the icon is, 0 to 1. Changes are animated.
  final double fill;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final ink = onTap == null ? p.inkFaint : color ?? p.ink;
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Pressable(
        onTap: onTap,
        label: badge > 0 ? '$label, $badge new' : label,
        excludeChildSemantics: true,
        dip: .88,
        radius: size / 2,
        child: SizedBox.square(
          dimension: size,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: background,
              shape: BoxShape.circle,
            ),
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                FillIcon(icon, fill: fill, size: iconSize, color: ink),
                PositionedDirectional(
                  top: size * .06,
                  start: size * .52,
                  child: CountDot(badge),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// An icon that fills in smoothly when [fill] changes.
class FillIcon extends StatelessWidget {
  const FillIcon(
    this.icon, {
    super.key,
    required this.fill,
    this.size = 24,
    this.color,
  });

  final IconData icon;
  final double fill;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: fill),
    duration: context.motion(Motion.base),
    builder: (context, v, _) =>
        Icon(icon, size: size, color: color, fill: v, weight: 500 + v * 100),
  );
}

/// A small count that pops in, and out again at zero.
class CountDot extends StatelessWidget {
  const CountDot(this.count, {super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final text = count > 99 ? '99+' : '$count';
    return AnimatedScale(
      scale: count > 0 ? 1 : 0,
      duration: context.motion(Motion.slow),
      curve: Motion.pop,
      child: count <= 0
          ? const SizedBox(width: 18, height: 18)
          : Container(
              constraints: const BoxConstraints(minWidth: 18),
              height: 18,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFCF2F30),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: p.canvas,
                  width: 1.5,
                  strokeAlign: BorderSide.strokeAlignOutside,
                ),
              ),
              child: Text(
                text,
                textScaler: TextScaler.noScaling,
                style: context.type.number.copyWith(
                  color: Colors.white,
                  fontSize: 11.5,
                  height: 1.1,
                ),
              ),
            ),
    );
  }
}
