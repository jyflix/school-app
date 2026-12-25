import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// A sheet of paper hanging from a pin. It sways when it is put up.
class PinnedPaper extends StatelessWidget {
  const PinnedPaper({
    super.key,
    required this.child,
    this.onTap,
    this.label,
    this.fresh = true,
    this.tilt = 0,
    this.sway = .03,
    this.color,
    this.padding = const EdgeInsets.fromLTRB(14, 22, 14, 14),
  });

  final Widget child;
  final VoidCallback? onTap;
  final String? label;

  /// Notices nobody has read yet hang from a bright pin.
  final bool fresh;

  /// How crookedly it was pinned, in radians.
  final double tilt;
  final double sway;
  final Color? color;
  final EdgeInsets padding;

  /// A small tilt that is always the same for the same notice.
  static double tiltFor(String id) => (stableUnit('tilt/$id') - .5) * .042;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final paper = DecoratedBox(
      decoration: BoxDecoration(
        color: color ?? (p.isDark ? p.raised : p.canvas),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: padding,
        child: SizedBox(width: double.infinity, child: child),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 7),
      child: Transform.rotate(
        angle: tilt,
        alignment: Alignment.topCenter,
        child: Swing(
          angle: tilt < 0 ? -sway : sway,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              if (onTap == null)
                paper
              else
                Pressable(onTap: onTap, radius: 6, label: label, child: paper),
              Positioned(top: -7, child: Pin(bright: fresh)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The round head of a drawing pin.
class Pin extends StatelessWidget {
  const Pin({super.key, this.bright = true, this.size = 17});

  final bool bright;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final color = bright ? p.accent : p.inkFaint;
    return ExcludeSemantics(
      child: AnimatedContainer(
        duration: context.motion(Motion.slow),
        width: size,
        height: size,
        alignment: const Alignment(-.35, -.45),
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: Container(
          width: size * .3,
          height: size * .3,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .6),
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }
}

/// The felt behind the notices.
class FeltBoard extends StatelessWidget {
  const FeltBoard({super.key, required this.child, this.padding = margin});

  static const margin = EdgeInsets.fromLTRB(12, 12, 12, 16);

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: context.colors.wash,
      borderRadius: BorderRadius.circular(Corners.panel),
    ),
    child: child,
  );
}
