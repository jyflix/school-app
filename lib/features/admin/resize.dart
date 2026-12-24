import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// Grows and shrinks with its child.
///
/// With motion off the size changes at once. An [AnimatedSize] that takes no
/// time at all cannot do that: it fails while it is being laid out.
class Resize extends StatelessWidget {
  const Resize({
    super.key,
    this.duration = Motion.slow,
    this.clip = Clip.hardEdge,
    required this.child,
  });

  final Duration duration;
  final Clip clip;
  final Widget child;

  @override
  Widget build(BuildContext context) => context.calm
      ? child
      : AnimatedSize(
          duration: duration,
          curve: Motion.enter,
          alignment: Alignment.topCenter,
          clipBehavior: clip,
          child: child,
        );
}
