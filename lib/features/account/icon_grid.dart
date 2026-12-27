import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// Round icons with their names under them, in even columns like on a phone's
/// home screen. Fewer stand side by side when the text is large.
class IconGrid extends StatelessWidget {
  const IconGrid({
    super.key,
    this.room = 82,
    this.most = 6,
    required this.children,
  });

  /// The least that each needs across, at the usual text size.
  final double room;

  /// How many may stand side by side.
  final int most;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final across = (box.maxWidth / (room * scale)).floor().clamp(2, most);
      return Wrap(
        runSpacing: 14,
        children: [
          for (final child in children)
            SizedBox(width: box.maxWidth / across, child: child),
        ],
      );
    },
  );
}

/// The name under a round icon.
class IconName extends StatelessWidget {
  const IconName(this.name, {super.key, this.strong = false});

  final String name;
  final bool strong;

  @override
  Widget build(BuildContext context) => WholeWords(
    name,
    textAlign: TextAlign.center,
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
    style: context.type.caption.copyWith(
      color: context.colors.ink,
      fontSize: 13.5,
      fontWeight: strong ? FontWeight.w700 : null,
      height: 1.2,
    ),
  );
}
