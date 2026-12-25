import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'resize.dart';
import 'reveal.dart';

/// Swaps one block of the page for another whenever [value] changes, such as a
/// chart for its table. Both stand at the top. The old one is gone before the
/// new one shows, and whatever is below glides along with the height.
class SwapBlock extends StatelessWidget {
  const SwapBlock({
    super.key,
    required this.value,
    required this.child,
    this.duration = Motion.slow,
  });

  final Object? value;
  final Widget child;
  final Duration duration;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: context.motion(duration),
    transitionBuilder: fadeThrough,
    layoutBuilder: (current, previous) => ClipRect(
      // What was taller does not hang over the page below while it goes.
      clipBehavior: previous.isEmpty ? Clip.none : Clip.hardEdge,
      child: Resize(
        duration: duration,
        // Slow to start, so that what is below does not leap off with a block
        // that is a lot taller.
        curve: Motion.move,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (final block in [...previous, ?current])
              // Only the new one counts for the height.
              Positioned(
                key: block.key,
                top: block == current ? null : 0,
                left: block == current ? null : 0,
                right: block == current ? null : 0,
                child: IgnorePointer(ignoring: block != current, child: block),
              ),
          ],
        ),
      ),
    ),
    // As wide as there is room, so that nothing starts off in a corner.
    child: SizedBox(key: ValueKey(value), width: double.infinity, child: child),
  );
}
