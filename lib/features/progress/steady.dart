import 'package:material_ui/material_ui.dart';

/// Keeps a page's children alive while the page arrives.
///
/// [PageFrame] wraps each child in a `Reveal`, which drops its wrappers when
/// the entrance ends. Flutter then builds everything under them again from
/// nothing, so a number would count up twice and a letter would open twice. A
/// key that belongs to this [page] and place carries each child across.
List<Widget> steady(BuildContext page, List<Widget> children) => [
  for (final (i, child) in children.indexed)
    KeyedSubtree(key: _PlaceKey(page, i), child: child),
];

class _PlaceKey extends GlobalKey {
  const _PlaceKey(this.page, this.place) : super.constructor();

  final BuildContext page;
  final int place;

  @override
  bool operator ==(Object other) =>
      other is _PlaceKey && identical(other.page, page) && other.place == place;

  @override
  int get hashCode => Object.hash(identityHashCode(page), place);
}
