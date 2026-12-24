import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'road_shape.dart';

/// Lets the road find the pieces of a unit after they are laid out.
class UnitKeys {
  UnitKeys(int topics) : topics = List.generate(topics, (_) => GlobalKey());

  final marker = GlobalKey();
  final block = GlobalKey();
  final List<GlobalKey> topics;
}

/// Something beside the road, on the side away from it, with room for a marker.
class RoadSide extends StatelessWidget {
  const RoadSide({
    super.key,
    required this.left,
    required this.markerKey,
    required this.child,
  });

  /// Whether the road runs down the left here.
  final bool left;
  final GlobalKey markerKey;
  final Widget child;

  /// How much of the width the road keeps for itself.
  static const lane = RoadShape.marker * 2 + 8;

  @override
  Widget build(BuildContext context) {
    final marker = SizedBox(
      width: lane,
      child: Align(
        alignment: Alignment.topCenter,
        child: SizedBox.square(key: markerKey, dimension: RoadShape.marker * 2),
      ),
    );
    final words = Expanded(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: RoadShape.marker * 2),
        child: Align(
          alignment: left ? Alignment.centerLeft : Alignment.centerRight,
          heightFactor: 1,
          child: child,
        ),
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: left ? [marker, words] : [words, marker],
    );
  }
}

/// One unit beside the road. Tap it and its topics unfold.
class RoadUnit extends StatelessWidget {
  const RoadUnit(
    this.unit, {
    super.key,
    required this.keys,
    required this.number,
    required this.left,
    required this.open,
    required this.current,
    required this.onToggle,
    this.onTopic,
  });

  final SyllabusUnit unit;
  final UnitKeys keys;
  final int number;
  final bool left;
  final bool open;

  /// Whether this is the unit the class is on.
  final bool current;
  final VoidCallback onToggle;
  final void Function(int topic)? onTopic;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final total = unit.topics.length;
    final (status, ink) = switch (unit.status) {
      UnitStatus.done => ('All $total topics taught', p.inkSoft),
      UnitStatus.teaching => ('${unit.doneTopics} of $total taught', p.inkSoft),
      UnitStatus.upcoming when current => ('Next to start', p.inkSoft),
      UnitStatus.upcoming => (Fmt.count(total, 'topic'), p.inkFaint),
    };
    final align = left ? TextAlign.left : TextAlign.right;
    final chevron = AnimatedRotation(
      turns: open ? .5 : 0,
      duration: context.motion(Motion.base),
      child: Icon(Symbols.expand_more_rounded, size: 22, color: p.inkFaint),
    );
    return KeyedSubtree(
      key: keys.block,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            expanded: open,
            child: Pressable(
              onTap: onToggle,
              label: 'Unit $number, ${unit.title}, $status',
              excludeChildSemantics: true,
              dip: .985,
              child: RoadSide(
                left: left,
                markerKey: keys.marker,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [
                    if (!left) chevron,
                    Flexible(
                      child: Column(
                        crossAxisAlignment: left
                            ? CrossAxisAlignment.start
                            : CrossAxisAlignment.end,
                        children: [
                          Text(
                            unit.title,
                            textAlign: align,
                            style: type.heading.copyWith(
                              fontSize: 20,
                              color:
                                  unit.status == UnitStatus.upcoming && !current
                                  ? p.inkSoft
                                  : p.ink,
                            ),
                          ),
                          Text(
                            status,
                            textAlign: align,
                            style: type.small.copyWith(color: ink),
                          ),
                        ],
                      ),
                    ),
                    if (left) chevron,
                  ],
                ),
              ),
            ),
          ),
          Unfold(
            open: open,
            child: Padding(
              padding: EdgeInsets.only(
                top: 4,
                left: left ? RoadSide.lane + 12 : 0,
                right: left ? 0 : RoadSide.lane + 12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, topic) in unit.topics.indexed)
                    _Topic(
                      topic,
                      key: keys.topics[i],
                      done: i < unit.doneTopics,
                      left: left,
                      onTap: onTopic == null ? null : () => onTopic!(i),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Topic extends StatelessWidget {
  const _Topic(
    this.text, {
    super.key,
    required this.done,
    required this.left,
    required this.onTap,
  });

  final String text;
  final bool done;
  final bool left;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final box = AnimatedContainer(
      duration: context.motion(Motion.base),
      width: 26,
      height: 26,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? p.accent : p.canvas,
        border: Border.all(
          width: 2,
          color: done
              ? p.accent
              : onTap == null
              ? p.line
              : p.inkFaint,
        ),
      ),
      child: DrawnTick(done: done, size: 18, width: 2.8, color: p.onAccent),
    );
    final words = Expanded(
      child: Text(
        text,
        textAlign: left ? TextAlign.left : TextAlign.right,
        style: context.type.body.copyWith(
          height: 1.3,
          color: done ? p.ink : p.inkSoft,
        ),
      ),
    );
    final row = ConstrainedBox(
      constraints: BoxConstraints(minHeight: onTap == null ? 40 : 46),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(spacing: 11, children: left ? [box, words] : [words, box]),
      ),
    );
    if (onTap == null) {
      return Semantics(
        label: done ? '$text, taught' : '$text, not taught yet',
        excludeSemantics: true,
        child: row,
      );
    }
    return Pressable(
      onTap: onTap,
      selected: done,
      label: done ? '$text, taught' : '$text, not taught yet',
      excludeChildSemantics: true,
      dip: .985,
      child: row,
    );
  }
}
