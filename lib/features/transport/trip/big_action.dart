import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// The one thing to do next, large enough for gloves.
class BigAction extends StatelessWidget {
  const BigAction(
    this.label, {
    super.key,
    required this.onTap,
    this.icon,
    this.kind = ButtonKind.primary,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final ButtonKind kind;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final (fill, ink) = switch (kind) {
      ButtonKind.primary => (p.accent, p.onAccent),
      ButtonKind.danger => (p.tint(p.bad), p.badText),
      ButtonKind.soft ||
      ButtonKind.plain => (p.wash, p.isDark ? p.ink : p.accent),
    };
    return Pressable(
      onTap: onTap,
      label: label,
      excludeChildSemantics: true,
      radius: 26,
      child: AnimatedContainer(
        duration: context.motion(Motion.base),
        constraints: const BoxConstraints(minHeight: 72),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(
          color: onTap == null ? p.surface : fill,
          borderRadius: BorderRadius.circular(26),
        ),
        child: Swap(
          value: label,
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 28, color: ink, fill: 1),
                const SizedBox(width: 12),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 3,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  // It is large to begin with. Growing further would only push the
                  // end of a stop's name off the button.
                  textScaler: MediaQuery.textScalerOf(context)
                      .clamp(maxScaleFactor: 1.25),
                  style: context.type.title.copyWith(
                    color: onTap == null ? p.inkFaint : ink,
                    height: 1.15,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
