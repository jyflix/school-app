import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'motion.dart';

/// Where a widget is on screen, for [flyTo]. Null when it is not showing.
Rect? rectOf(GlobalKey key) {
  final box = key.currentContext?.findRenderObject();
  if (box is! RenderBox || !box.hasSize || !box.attached) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}

/// Sends [child] flying in an arc from one place on screen to another, such as
/// a dish to the tray or a star to a student. Completes when it lands.
///
/// Both rectangles are in screen coordinates; see [rectOf].
Future<void> flyTo(
  BuildContext context, {
  required Rect from,
  required Rect to,
  required Widget child,
  Duration duration = const Duration(milliseconds: 640),
  double lift = 80,
  double spin = 0,
}) {
  if (context.calm) return Future.value();
  final overlay = Overlay.of(context, rootOverlay: true);
  final done = Completer<void>();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Flight(
      from: from,
      to: to,
      duration: duration,
      lift: lift,
      spin: spin,
      onLand: () {
        entry.remove();
        if (!done.isCompleted) done.complete();
      },
      // Keeps the colours and text styles of where it came from.
      child: InheritedTheme.capture(
        from: context,
        to: overlay.context,
      ).wrap(child),
    ),
  );
  overlay.insert(entry);
  return done.future;
}

class _Flight extends StatefulWidget {
  const _Flight({
    required this.from,
    required this.to,
    required this.duration,
    required this.lift,
    required this.spin,
    required this.onLand,
    required this.child,
  });

  final Rect from;
  final Rect to;
  final Duration duration;
  final double lift;
  final double spin;
  final VoidCallback onLand;
  final Widget child;

  @override
  State<_Flight> createState() => _FlightState();
}

class _FlightState extends State<_Flight> with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: widget.duration)
        ..addStatusListener((s) {
          if (s.isCompleted) widget.onLand();
        })
        ..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final t = Motion.move.transform(_controller.value);
        final rect = Rect.lerp(widget.from, widget.to, t)!;
        final arc = math.sin(t * math.pi) * widget.lift;
        // Fades out over the last stretch, as if absorbed.
        final fade = ((_controller.value - .86) / .14).clamp(0.0, 1.0);
        return Stack(
          children: [
            Positioned.fromRect(
              rect: rect.shift(Offset(0, -arc)),
              child: Opacity(
                opacity: 1 - fade,
                child: Transform.rotate(
                  angle: widget.spin * t,
                  child: FittedBox(child: child),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}
