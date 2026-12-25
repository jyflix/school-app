import 'package:material_ui/material_ui.dart';

import 'motion.dart';

/// Grows and shrinks smoothly with its child.
class Resize extends StatelessWidget {
  const Resize({
    super.key,
    required this.child,
    this.duration = Motion.base,
    this.curve = Motion.enter,
    this.alignment = Alignment.topCenter,
    this.clip = Clip.hardEdge,
    this.onEnd,
  });

  final Widget child;
  final Duration duration;
  final Curve curve;
  final AlignmentGeometry alignment;
  final Clip clip;
  final VoidCallback? onEnd;

  /// An [AnimatedSize] that takes no time at all finishes while it is still
  /// being laid out, which is an error. With motion off it gets one tick, too
  /// short to see.
  static const _atOnce = Duration(microseconds: 1);

  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: context.calm ? _atOnce : duration,
    curve: curve,
    alignment: alignment,
    clipBehavior: clip,
    onEnd: onEnd,
    child: child,
  );
}
