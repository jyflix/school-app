import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/core.dart';
import '../data/data.dart';

/// Lets a parent choose which child a page is about. Put it at the top of any
/// page that uses `session.focusStudent`; it shows nothing for students, or for
/// parents of one child.
class ChildSwitch extends StatelessWidget {
  const ChildSwitch({
    super.key,
    this.padding = const EdgeInsets.only(bottom: 16),
    this.among,
  });

  final EdgeInsets padding;

  /// The children to choose from, on a page that is not about all of them.
  final List<Student>? among;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionStore>();
    if (session.role != Role.parent) return const SizedBox.shrink();
    final children =
        among ?? context.watch<DirectoryStore>().childrenOf(session.me.id);
    if (children.length < 2) return const SizedBox.shrink();
    final focus = session.focusStudent.id;
    return Padding(
      padding: padding,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final c in children)
            _ChildPill(
              c,
              selected: c.id == focus,
              onTap: () => session.pickChild(c.id),
            ),
        ],
      ),
    );
  }
}

class _ChildPill extends StatelessWidget {
  const _ChildPill(this.child, {required this.selected, required this.onTap});

  final Student child;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Pressable(
      onTap: onTap,
      selected: selected,
      radius: 26,
      dip: .94,
      child: AnimatedContainer(
        duration: context.motion(Motion.base),
        curve: Motion.enter,
        padding: const EdgeInsetsDirectional.fromSTEB(5, 5, 16, 5),
        // An outline, so that the solid colour is left for what the page itself
        // asks.
        decoration: BoxDecoration(
          color: selected ? p.wash : p.surface,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: selected ? p.accent : p.accent.withValues(alpha: 0),
            width: 2,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(child: Avatar(child, size: 36)),
            const SizedBox(width: 9),
            Text(
              child.firstName,
              style: context.type.label.copyWith(
                color: selected ? p.ink : p.inkSoft,
                fontSize: 15.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
