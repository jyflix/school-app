import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

extension LargeText on BuildContext {
  /// The phone is set to text so large that what usually stands side by side has
  /// to go one below the other.
  bool get largeText => MediaQuery.textScalerOf(this).scale(1) >= 1.3;
}

/// A [Tag] that is never cut short: with large text it becomes a line with an
/// icon, which can wrap.
class FullTag extends StatelessWidget {
  const FullTag(
    this.label, {
    super.key,
    required this.icon,
    this.tone = Tone.plain,
  });

  final String label;
  final IconData icon;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    if (!context.largeText) return Tag(label, icon: icon, tone: tone);
    final p = context.colors;
    final color = switch (tone) {
      Tone.warn => p.warnText,
      Tone.bad => p.badText,
      Tone.good => p.goodText,
      _ => p.inkSoft,
    };
    return Text.rich(
      TextSpan(
        children: [
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: Icon(icon, size: 20, color: color, fill: 1),
            ),
          ),
          TextSpan(text: label),
        ],
      ),
      style: context.type.small.copyWith(
        color: color,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
