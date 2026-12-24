import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../core/motion/motion.dart';

/// The app's biggest transition, kept for moments when everything changes:
/// signing in, switching person, and going from light to dark.
///
/// The old screen stays put while the new one opens behind it through a growing
/// circle, edged with the sun's colour.
class SunReveal extends StatefulWidget {
  const SunReveal({super.key, required this.child});

  final Widget child;

  /// Makes a [change] and reveals the result from [origin]. Without one it
  /// starts under the finger that touched the widget [context] belongs to, or in
  /// the middle of that widget.
  static void run(BuildContext context, VoidCallback change, {Offset? origin}) {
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
    state._run(change, from ?? Offset.zero);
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
        duration: const Duration(milliseconds: 850),
      )..addStatusListener((s) {
        if (s.isCompleted) _clear();
      });

  ui.Image? _before;
  Offset _origin = Offset.zero;

  /// Where the last finger came down.
  Offset? _touch;

  void _run(VoidCallback change, Offset origin) {
    final object = _boundary.currentContext?.findRenderObject();
    ui.Image? picture;
    if (object is RenderRepaintBoundary && !object.debugNeedsPaintSafe) {
      picture = object.toImageSync(
        pixelRatio: MediaQuery.devicePixelRatioOf(context),
      );
    }
    _before?.dispose();
    setState(() {
      _before = picture;
      _origin = origin;
    });
    change();
    if (picture != null) _controller.forward(from: 0);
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

class _RevealPainter extends CustomPainter {
  const _RevealPainter(this.picture, this.origin, this.t, this.sun);

  final ui.Image picture;
  final Offset origin;
  final double t;
  final Color sun;

  @override
  void paint(Canvas canvas, Size size) {
    final reach = [
      origin,
      origin - Offset(size.width, 0),
      origin - Offset(0, size.height),
      origin - Offset(size.width, size.height),
    ].map((o) => o.distance).reduce(math.max);
    final eased = Curves.easeInOutCubic.transform(t);
    final radius = reach * eased;
    final ring = 64 * math.sin(math.pi * math.min(1, t * 1.15)).clamp(0.0, 1.0);
    final all = Offset.zero & size;
    canvas
      ..save()
      ..clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(all)
          ..addOval(Rect.fromCircle(center: origin, radius: radius + ring)),
      )
      ..drawImageRect(
        picture,
        Offset.zero & Size(picture.width.toDouble(), picture.height.toDouble()),
        all,
        Paint()..filterQuality = FilterQuality.medium,
      )
      ..restore()
      ..drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addOval(Rect.fromCircle(center: origin, radius: radius + ring))
          ..addOval(Rect.fromCircle(center: origin, radius: radius)),
        Paint()..color = sun,
      );
  }

  @override
  bool shouldRepaint(_RevealPainter old) =>
      old.t != t || old.picture != picture;
}
