import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../core/motion/motion.dart';
import '../core/motion/tap_guard.dart';

/// The app's biggest transition, kept for moments when everything changes:
/// signing in, switching person, and going from light to dark.
///
/// The sun comes up over the old screen, which stays put, and opens. The new one
/// is behind it.
class SunReveal extends StatefulWidget {
  const SunReveal({super.key, required this.child});

  final Widget child;

  /// Makes a [change] and reveals the result from [origin]. Without one it
  /// starts under the finger that touched the widget [context] belongs to, or in
  /// the middle of that widget. If that is the picture of somebody, the sun can
  /// come up [inside] it.
  static void run(
    BuildContext context,
    VoidCallback change, {
    Offset? origin,
    bool inside = false,
  }) {
    TapGuard.of(context)?.hold();
    final state = context.findAncestorStateOfType<_SunRevealState>();
    if (state == null || context.calm) return change();
    var from = origin;
    if (from == null) {
      final box = context.findRenderObject();
      if (box is RenderBox && box.hasSize) {
        final area = box.localToGlobal(Offset.zero) & box.size;
        final touch = state._touch;
        from = touch != null && area.contains(touch) ? touch : area.center;
      }
    }
    state._run(change, from ?? Offset.zero, inside);
  }

  @override
  State<SunReveal> createState() => _SunRevealState();
}

class _SunRevealState extends State<SunReveal>
    with SingleTickerProviderStateMixin {
  final _boundary = GlobalKey();
  late final _controller =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 630),
      )..addStatusListener((s) {
        if (s.isCompleted) _clear();
      });

  ui.Image? _before;
  Offset _origin = Offset.zero;
  bool _inside = false;

  /// Where the last finger came down.
  Offset? _touch;

  void _run(VoidCallback change, Offset origin, bool inside) {
    final object = _boundary.currentContext?.findRenderObject();
    ui.Image? picture;
    if (object is RenderRepaintBoundary && !object.debugNeedsPaintSafe) {
      picture = object.toImageSync(
        pixelRatio: MediaQuery.devicePixelRatioOf(context),
      );
    }
    _before?.dispose();
    _controller.value = 0;
    setState(() {
      _before = picture;
      _origin = origin;
      _inside = inside;
    });
    change();
    if (picture == null) return;
    // The new screen may take a slow phone a while to build. The sun waits for
    // it, or the first part of its way would be skipped.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && picture == _before) _controller.forward();
    });
  }

  void _clear() {
    final old = _before;
    setState(() => _before = null);
    old?.dispose();
  }

  @override
  void dispose() {
    _controller.dispose();
    _before?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    textDirection: TextDirection.ltr,
    fit: StackFit.expand,
    children: [
      Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (e) => _touch = e.position,
        child: RepaintBoundary(key: _boundary, child: widget.child),
      ),
      if (_before case final picture?)
        AbsorbPointer(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) => CustomPaint(
              painter: _RevealPainter(
                picture,
                _origin,
                _controller.value,
                const Color(0xFFFFC93C),
                inside: _inside,
              ),
            ),
          ),
        ),
    ],
  );
}

extension on RenderRepaintBoundary {
  /// Before the first frame there is nothing to copy.
  bool get debugNeedsPaintSafe {
    var needs = false;
    assert(() {
      needs = debugNeedsPaint;
      return true;
    }());
    return needs || !hasSize;
  }
}

/// The first [part] of another curve. Whatever follows it is still on its way
/// when it leaves.
class _Leaving extends Curve {
  const _Leaving(this.curve, this.part);

  final Curve curve;
  final double part;

  @override
  double transformInternal(double t) =>
      curve.transform(t * part) / curve.transform(part);
}

class _RevealPainter extends CustomPainter {
  const _RevealPainter(
    this.picture,
    this.origin,
    this.t,
    this.sun, {
    required this.inside,
  });

  final ui.Image picture;
  final Offset origin;
  final double t;
  final Color sun;
  final bool inside;

  /// First there is a whole sun as large as the picture of somebody. It only
  /// opens once it is on its way, so there is never a little hole in it. And it
  /// does not slow down before the last of it has left the screen.
  static const _up = .19;
  static const _whole = Interval(0, _up, curve: Curves.easeOut);
  static const _open = Interval(
    _up,
    1,
    curve: _Leaving(Cubic(.3, 0, .3, 1), .62),
  );
  static const _size = 30.0;
  static const _rim = 64.0;

  @override
  void paint(Canvas canvas, Size size) {
    final reach = [
      origin,
      origin - Offset(size.width, 0),
      origin - Offset(0, size.height),
      origin - Offset(size.width, size.height),
    ].map((o) => o.distance).reduce(math.max);
    final whole = _whole.transform(t);
    final rising = inside && whole < 1;
    final radius =
        _size * (inside ? 1 : whole) +
        (reach + _rim - _size) * _open.transform(t);
    final sunlit = Rect.fromCircle(center: origin, radius: radius);
    final hole = sunlit.deflate(math.min(radius, _rim));
    final all = Offset.zero & size;
    canvas.save();
    if (!rising) {
      canvas.clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(all)
          ..addOval(sunlit),
      );
    }
    canvas
      ..drawImageRect(
        picture,
        Offset.zero & Size(picture.width.toDouble(), picture.height.toDouble()),
        all,
        Paint()..filterQuality = FilterQuality.medium,
      )
      ..restore();
    if (rising) {
      canvas
        ..clipPath(Path()..addOval(sunlit))
        ..drawCircle(
          origin + Offset(0, _size * 2 * (1 - whole)),
          _size,
          Paint()..color = sun,
        );
      return;
    }
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addOval(sunlit)
        ..addOval(hole),
      Paint()..color = sun,
    );
  }

  @override
  bool shouldRepaint(_RevealPainter old) =>
      old.t != t || old.picture != picture;
}
