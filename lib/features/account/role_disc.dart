import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// The sign of a role: its icon on a round disc. The sun comes up behind the
/// role you are, as it does behind the current tab.
class RoleDisc extends StatelessWidget {
  const RoleDisc(
    this.role, {
    super.key,
    required this.size,
    required this.picked,
    this.onHill = false,
  });

  final Role role;
  final double size;
  final bool picked;

  /// White, to stand out from the colour of a hill.
  final bool onHill;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final own = Palette.of(role, onHill ? Brightness.light : p.brightness);
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: onHill ? Colors.white : own.wash,
              shape: BoxShape.circle,
            ),
            child: const SizedBox.expand(),
          ),
          AnimatedScale(
            scale: picked ? 1.12 : 0,
            duration: context.motion(picked ? Motion.slow : Motion.quick),
            curve: picked ? Motion.pop : Curves.easeIn,
            child: DecoratedBox(
              decoration: BoxDecoration(color: p.sun, shape: BoxShape.circle),
              child: const SizedBox.expand(),
            ),
          ),
          Icon(
            role.icon,
            size: size * .52,
            fill: 1,
            color: picked ? p.onSun : own.accent,
          ),
        ],
      ),
    );
  }
}
