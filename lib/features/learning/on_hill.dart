import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// A white button for the hill, where the usual one would disappear.
class HillButton extends StatelessWidget {
  const HillButton(
    this.label, {
    super.key,
    required this.onTap,
    this.icon,
    this.wide = false,
    this.quiet = false,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;

  /// Fills the width it is given.
  final bool wide;

  /// White on the hill rather than the hill on white.
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final ink = quiet ? Colors.white : p.hill;
    // Large words need the room more than an icon does.
    final icon = MediaQuery.textScalerOf(context).scale(10) < 13
        ? this.icon
        : null;
    return Pressable(
      onTap: onTap,
      radius: Corners.tile,
      child: Container(
        constraints: BoxConstraints(
          minHeight: 52,
          minWidth: wide ? double.infinity : 0,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        decoration: BoxDecoration(
          color: quiet ? Colors.white.withValues(alpha: .17) : Colors.white,
          borderRadius: BorderRadius.circular(Corners.tile),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 22, color: ink, fill: 1),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: context.type.label.copyWith(color: ink, fontSize: 16.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One of a few choices on the hill. The chosen one turns white.
class HillPill extends StatelessWidget {
  const HillPill(
    this.label, {
    super.key,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final ink = selected ? p.hill : Colors.white;
    return Pressable(
      onTap: onTap,
      selected: selected,
      dip: .94,
      radius: 99,
      child: AnimatedContainer(
        duration: context.motion(Motion.base),
        curve: Motion.enter,
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        padding: EdgeInsetsDirectional.fromSTEB(
          icon == null ? 16 : 12,
          9,
          16,
          9,
        ),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: selected ? 1 : .17),
          borderRadius: BorderRadius.circular(99),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 19, color: ink, fill: selected ? 1 : 0),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.label.copyWith(color: ink, fontSize: 15.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
